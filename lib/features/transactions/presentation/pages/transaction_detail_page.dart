import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../providers/transaction_providers.dart';

/// Halaman Detail Transaksi (lengkap dengan HPP, laba kotor, struk, dan void/retur).
class TransactionDetailPage extends ConsumerWidget {
  const TransactionDetailPage({super.key, required this.transactionId});

  final String transactionId;

  Future<void> _confirmReversal(
    BuildContext context,
    WidgetRef ref, {
    required String reversalType,
  }) async {
    final reasonController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final title = reversalType == 'VOID'
        ? 'Void Transaksi?'
        : 'Retur Transaksi?';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Catatan pembalik akan dibuat untuk pembayaran, stok, penjualan, HPP, dan arus kas. Tindakan ini tidak dapat diulang.',
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: reasonController,
                label: 'Alasan *',
                hintText: 'Contoh: Salah input pesanan / dibatalkan pelanggan',
                maxLines: 2,
                validator: (v) =>
                    Validators.requiredText(v, fieldName: 'Alasan'),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: Text(
              reversalType == 'VOID' ? 'Proses Void' : 'Proses Retur',
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(transactionRepositoryProvider)
          .reverseTransaction(
            transactionId: transactionId,
            reversalType: reversalType,
            reason: reasonController.text,
          );
      ref.invalidate(transactionDetailProvider(transactionId));
      ref.invalidate(transactionsListProvider);
      ref.invalidate(productsProvider);
      invalidateInventoryProviders(ref);
      if (context.mounted) {
        AppSnackbar.showSuccess(
          context,
          reversalType == 'VOID'
              ? 'Transaksi berhasil di-void.'
              : 'Transaksi berhasil diretur.',
        );
      }
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(transactionDetailProvider(transactionId));

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Transaksi')),
      body: detailAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () =>
              ref.invalidate(transactionDetailProvider(transactionId)),
        ),
        data: (detail) {
          if (detail == null) {
            return const AppEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Transaksi Tidak Ditemukan',
              subtitle: 'Data transaksi tidak tersedia.',
            );
          }

          final txn = detail.transaction;
          final payment = detail.payment;
          final reversal = detail.reversal;
          final createdLocal =
              DateTime.tryParse(txn.createdAt)?.toLocal() ?? DateTime.now();
          final canReverse = txn.paymentStatus == AppConstants.statusPaid;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              txn.transactionNumber,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          AppStatusIndicator(
                            label: txn.paymentStatus,
                            tone: txn.paymentStatus == AppConstants.statusPaid
                                ? AppStatusTone.success
                                : AppStatusTone.error,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DateFormatter.formatDateTime(createdLocal),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: <Widget>[
                          AppStatusIndicator(
                            label:
                                txn.paymentMethod ==
                                    AppConstants.paymentMethodCash
                                ? 'CASH'
                                : 'QRIS SIMULASI',
                            tone: AppStatusTone.info,
                          ),
                          if (txn.isSimulation)
                            const AppStatusIndicator(
                              label: 'SIMULASI',
                              tone: AppStatusTone.simulation,
                            ),
                        ],
                      ),
                      if (txn.customerName != null ||
                          txn.tableNumber != null ||
                          txn.orderNotes != null) ...<Widget>[
                        const Divider(height: 20),
                        if (txn.customerName != null)
                          Text('Pelanggan: ${txn.customerName}'),
                        if (txn.tableNumber != null)
                          Text('Meja: ${txn.tableNumber}'),
                        if (txn.orderNotes != null)
                          Text('Catatan: ${txn.orderNotes}'),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Daftar Item
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Daftar Produk',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      ...detail.items.map((item) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(item.productNameSnapshot),
                                    Text(
                                      '${item.quantity} × ${CurrencyFormatter.format(item.sellingPriceSnapshot)} (HPP ${CurrencyFormatter.format(item.hppSnapshot)})',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Text(CurrencyFormatter.format(item.lineSubtotal)),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Subtotal',
                        value: CurrencyFormatter.format(txn.subtotal),
                      ),
                      if (txn.discountAmount > 0)
                        _DetailRow(
                          label: 'Diskon',
                          value:
                              '-${CurrencyFormatter.format(txn.discountAmount)}',
                        ),
                      if (txn.taxEnabled)
                        _DetailRow(
                          label: txn.taxDisplayLabel,
                          value: CurrencyFormatter.format(txn.taxAmount),
                        ),
                      _DetailRow(
                        label: 'Grand Total',
                        value: CurrencyFormatter.format(txn.grandTotal),
                        isBold: true,
                      ),
                      const Divider(height: 20),
                      _DetailRow(
                        label: 'Total HPP',
                        value: CurrencyFormatter.format(txn.totalHpp),
                      ),
                      _DetailRow(
                        label: 'Laba Kotor',
                        value: CurrencyFormatter.format(txn.grossProfit),
                        isBold: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              if (payment != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Pembayaran',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          label: 'Status Pembayaran',
                          value: payment.status,
                        ),
                        _DetailRow(
                          label: 'Uang Diterima',
                          value: CurrencyFormatter.format(
                            payment.amountReceived,
                          ),
                        ),
                        _DetailRow(
                          label: 'Kembalian',
                          value: CurrencyFormatter.format(payment.changeAmount),
                        ),
                      ],
                    ),
                  ),
                ),

              if (reversal != null) ...<Widget>[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Catatan Pembalikan (${reversal.reversalType})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text('Alasan: ${reversal.reason}'),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 16),
              AppPrimaryButton(
                label: 'Lihat Struk Digital',
                icon: Icons.receipt_outlined,
                onPressed: () => context.push(RoutePaths.receiptPath(txn.id)),
              ),
              if (canReverse) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppSecondaryButton(
                        label: 'Void Transaksi',
                        isDestructive: true,
                        onPressed: () => _confirmReversal(
                          context,
                          ref,
                          reversalType: 'VOID',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppSecondaryButton(
                        label: 'Retur Transaksi',
                        isDestructive: true,
                        onPressed: () => _confirmReversal(
                          context,
                          ref,
                          reversalType: 'RETURN',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    final style = isBold
        ? Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(label, style: style),
          Text(value, style: style),
        ],
      ),
    );
  }
}
