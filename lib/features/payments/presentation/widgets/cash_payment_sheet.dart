import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../../transactions/domain/entities/transaction_entities.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';

/// Menampilkan bottom sheet pembayaran tunai (Cash) dengan validasi kembalian.
Future<void> showCashPaymentSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context,
    title: 'Pembayaran Tunai (Cash)',
    builder: (_) => const _CashPaymentBody(),
  );
}

class _CashPaymentBody extends ConsumerStatefulWidget {
  const _CashPaymentBody();

  @override
  ConsumerState<_CashPaymentBody> createState() => _CashPaymentBodyState();
}

class _CashPaymentBodyState extends ConsumerState<_CashPaymentBody> {
  final _amountController = TextEditingController();
  final String _idempotencyKey = IdGenerator.newUuid();
  int _amountReceived = 0;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void _setQuickAmount(int amount) {
    setState(() {
      _amountReceived = amount;
      _amountController.text = CurrencyFormatter.format(
        amount,
        withPrefix: false,
      );
    });
  }

  Future<void> _submitCashPayment() async {
    if (_isSubmitting) return;
    final cart = ref.read(cashierCartProvider);
    final config = ref.read(posConfigProvider);
    final calc = cart.tryCalculate(config);
    if (calc == null) {
      AppSnackbar.showError(context, 'Data keranjang tidak valid.');
      return;
    }
    if (_amountReceived < calc.grandTotal) {
      AppSnackbar.showError(
        context,
        'Uang diterima kurang dari total tagihan.',
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final detail = await ref
          .read(transactionRepositoryProvider)
          .checkout(
            CheckoutRequest(
              idempotencyKey: _idempotencyKey,
              items: cart.items
                  .map(
                    (e) => CheckoutItemInput(
                      productId: e.product.id,
                      quantity: e.quantity,
                    ),
                  )
                  .toList(),
              discountType: cart.discountType,
              discountValue: cart.discountValue,
              taxEnabled: config.taxEnabled,
              taxLabel: config.taxLabel,
              taxRateBps: config.taxRateBps,
              paymentMethod: AppConstants.paymentMethodCash,
              amountReceived: _amountReceived,
              isSimulation: config.isSimulationMode,
              customerName: cart.customerName,
              tableNumber: cart.tableNumber,
              orderNotes: cart.orderNotes,
            ),
          );

      ref.read(cashierCartProvider.notifier).clearCart();
      ref.invalidate(cashierProductsProvider);
      ref.invalidate(productsProvider);
      ref.invalidate(transactionsListProvider);
      invalidateInventoryProviders(ref);

      if (!mounted) return;
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push(RoutePaths.receiptPath(detail.transaction.id));
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cashierCartProvider);
    final config = ref.watch(posConfigProvider);
    final calc = cart.tryCalculate(config);
    if (calc == null) {
      return const AppErrorState(message: 'Keranjang kosong atau tidak valid.');
    }

    final grandTotal = calc.grandTotal;
    final diff = _amountReceived - grandTotal;
    final isEnough = _amountReceived >= grandTotal;
    final quickAmounts = <int>{
      grandTotal,
      10000,
      20000,
      50000,
      100000,
    }.where((a) => a >= grandTotal || a == grandTotal).toList()..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (config.isSimulationMode) ...<Widget>[
          const AppStatusIndicator(
            label: 'MODE SIMULASI — Tidak mengurangi stok & tidak masuk laporan aktual',
            tone: AppStatusTone.simulation,
            icon: Icons.science_outlined,
          ),
          const SizedBox(height: 12),
        ],
        AppFinancialSummaryCard(
          title: 'Total Tagihan',
          amount: grandTotal,
          icon: Icons.receipt_long_outlined,
        ),
        const SizedBox(height: 14),
        AppCurrencyField(
          controller: _amountController,
          label: 'Uang Diterima *',
          onAmountChanged: (val) => setState(() => _amountReceived = val),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: quickAmounts.map((amount) {
            final label = amount == grandTotal
                ? 'Uang Pas'
                : CurrencyFormatter.format(amount);
            return ActionChip(
              label: Text(label),
              onPressed: () => _setQuickAmount(amount),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  isEnough ? 'Uang Kembalian' : 'Kekurangan Pembayaran',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  CurrencyFormatter.format(diff.abs()),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: isEnough
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        AppPrimaryButton(
          label: 'Selesaikan Pembayaran',
          icon: Icons.check_circle_outline,
          isLoading: _isSubmitting,
          onPressed: isEnough ? _submitCashPayment : null,
        ),
      ],
    );
  }
}
