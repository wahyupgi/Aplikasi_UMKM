import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../providers/transaction_providers.dart';

/// Halaman Preview, Simpan PDF, dan Bagikan Struk Digital Pelanggan.
/// Tidak pernah menampilkan HPP atau laba kotor.
class ReceiptPage extends ConsumerWidget {
  const ReceiptPage({super.key, required this.transactionId});

  final String transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(transactionDetailProvider(transactionId));
    final profile = ref.watch(businessProfileProvider).value;

    return Scaffold(
      appBar: AppBar(title: const Text('Struk Digital')),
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
              icon: Icons.receipt_outlined,
              title: 'Struk Tidak Ditemukan',
              subtitle: 'Transaksi tidak ditemukan.',
            );
          }

          final txn = detail.transaction;
          final payment = detail.payment;
          final createdLocal =
              DateTime.tryParse(txn.createdAt)?.toLocal() ?? DateTime.now();
          final businessName = (profile?.businessName ?? AppConstants.appName)
              .toUpperCase();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (txn.isSimulation) ...<Widget>[
                        const Center(
                          child: AppStatusIndicator(
                            label: 'SIMULASI — BUKAN BUKTI PEMBAYARAN',
                            tone: AppStatusTone.simulation,
                            icon: Icons.science_outlined,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        businessName,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        'UsahaFlow Mobile POS',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (profile?.address != null)
                        Text(
                          profile!.address!,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const Divider(height: 24),
                      Text(
                        txn.transactionNumber,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        DateFormatter.formatDateTime(createdLocal),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (txn.customerName != null)
                        Text(
                          'Pelanggan: ${txn.customerName}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (txn.tableNumber != null)
                        Text(
                          'Meja: ${txn.tableNumber}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const Divider(height: 20),
                      ...detail.items.map((item) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${item.productNameSnapshot}  x${item.quantity}',
                                ),
                              ),
                              Text(CurrencyFormatter.format(item.lineSubtotal)),
                            ],
                          ),
                        );
                      }),
                      const Divider(height: 20),
                      _ReceiptRow(
                        label: 'Subtotal',
                        value: CurrencyFormatter.format(txn.subtotal),
                      ),
                      if (txn.discountAmount > 0)
                        _ReceiptRow(
                          label: 'Diskon',
                          value:
                              '-${CurrencyFormatter.format(txn.discountAmount)}',
                        ),
                      if (txn.taxEnabled)
                        _ReceiptRow(
                          label: txn.taxDisplayLabel,
                          value: CurrencyFormatter.format(txn.taxAmount),
                        ),
                      const SizedBox(height: 4),
                      _ReceiptRow(
                        label: 'TOTAL',
                        value: CurrencyFormatter.format(txn.grandTotal),
                        isBold: true,
                      ),
                      const Divider(height: 20),
                      _ReceiptRow(
                        label: 'Pembayaran',
                        value:
                            txn.paymentMethod == AppConstants.paymentMethodCash
                            ? 'CASH'
                            : 'QRIS SIMULASI',
                      ),
                      if (txn.paymentMethod == AppConstants.paymentMethodCash &&
                          payment != null) ...<Widget>[
                        _ReceiptRow(
                          label: 'Tunai',
                          value: CurrencyFormatter.format(
                            payment.amountReceived,
                          ),
                        ),
                        _ReceiptRow(
                          label: 'Kembalian',
                          value: CurrencyFormatter.format(payment.changeAmount),
                        ),
                      ],
                      const Divider(height: 24),
                      Text(
                        'Terima Kasih',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AppPrimaryButton(
                label: 'Cetak / Simpan PDF',
                icon: Icons.picture_as_pdf_outlined,
                onPressed: () async {
                  await Printing.layoutPdf(
                    name: 'Struk_${txn.transactionNumber}',
                    onLayout: (_) => ref
                        .read(receiptServiceProvider)
                        .buildReceiptPdf(
                          detail: detail,
                          businessProfile: profile,
                        ),
                  );
                },
              ),
              const SizedBox(height: 10),
              AppSecondaryButton(
                label: 'Bagikan Struk',
                icon: Icons.share_outlined,
                onPressed: () async {
                  await ref
                      .read(receiptServiceProvider)
                      .shareReceiptPdf(
                        detail: detail,
                        businessProfile: profile,
                      );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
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
        ? Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700)
        : Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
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
