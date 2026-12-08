import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/route_paths.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../payments/presentation/widgets/cash_payment_sheet.dart';
import '../../domain/entities/cart_models.dart';
import '../../domain/services/pos_calculator.dart';
import '../providers/cashier_providers.dart';

/// Menampilkan ringkasan keranjang, diskon, info pelanggan, dan pilihan pembayaran.
Future<void> showCartCheckoutSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context,
    title: 'Keranjang & Checkout',
    builder: (_) => const _CartCheckoutBody(),
  );
}

class _CartCheckoutBody extends ConsumerStatefulWidget {
  const _CartCheckoutBody();

  @override
  ConsumerState<_CartCheckoutBody> createState() => _CartCheckoutBodyState();
}

class _CartCheckoutBodyState extends ConsumerState<_CartCheckoutBody> {
  late final TextEditingController _customerController;
  late final TextEditingController _tableController;
  late final TextEditingController _notesController;
  late final TextEditingController _discountController;

  @override
  void initState() {
    super.initState();
    final cart = ref.read(cashierCartProvider);
    _customerController = TextEditingController(text: cart.customerName);
    _tableController = TextEditingController(text: cart.tableNumber);
    _notesController = TextEditingController(text: cart.orderNotes);
    _discountController = TextEditingController(
      text: cart.discountType == DiscountType.percent
          ? '${(cart.discountValue / 100).round()}'
          : (cart.discountValue > 0 ? '${cart.discountValue}' : ''),
    );
  }

  @override
  void dispose() {
    _customerController.dispose();
    _tableController.dispose();
    _notesController.dispose();
    _discountController.dispose();
    super.dispose();
  }

  void _updateOrderInfo() {
    ref
        .read(cashierCartProvider.notifier)
        .setOrderInfo(
          customerName: _customerController.text,
          tableNumber: _tableController.text,
          orderNotes: _notesController.text,
        );
  }

  void _onDiscountChanged(DiscountType type, String raw) {
    final notifier = ref.read(cashierCartProvider.notifier);
    if (type == DiscountType.none) {
      _discountController.clear();
      notifier.setDiscount(DiscountType.none, 0);
      return;
    }
    if (type == DiscountType.nominal) {
      final nominal = CurrencyFormatter.parse(raw);
      notifier.setDiscount(DiscountType.nominal, nominal);
    } else {
      final pct = int.tryParse(raw.trim()) ?? 0;
      notifier.setDiscount(DiscountType.percent, pct * 100);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cashierCartProvider);
    final config = ref.watch(posConfigProvider);
    final theme = Theme.of(context);

    if (cart.items.isEmpty) {
      return const AppEmptyState(
        icon: Icons.shopping_cart_outlined,
        title: 'Keranjang Kosong',
        subtitle: 'Pilih produk di halaman kasir untuk memulai transaksi.',
      );
    }

    PosCalculationResult? calc;
    String? calcError;
    try {
      calc = PosCalculator.calculate(
        items: cart.items,
        discountType: cart.discountType,
        discountValue: cart.discountValue,
        taxEnabled: config.taxEnabled,
        taxRateBps: config.taxRateBps,
      );
    } catch (e) {
      calcError = e.toString().replaceFirst('ValidationException: ', '');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ...cart.items.map((item) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.product.name,
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        '${CurrencyFormatter.format(item.product.sellingPrice)} × ${item.quantity} = ${CurrencyFormatter.format(item.lineSubtotal)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Kurangi',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () => ref
                      .read(cashierCartProvider.notifier)
                      .decrement(item.product.id),
                ),
                Text('${item.quantity}', style: theme.textTheme.titleSmall),
                IconButton(
                  tooltip: 'Tambah',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () => ref
                      .read(cashierCartProvider.notifier)
                      .increment(item.product.id),
                ),
                IconButton(
                  tooltip: 'Hapus item',
                  icon: Icon(
                    Icons.delete_outline,
                    color: theme.colorScheme.error,
                  ),
                  onPressed: () => ref
                      .read(cashierCartProvider.notifier)
                      .removeItem(item.product.id),
                ),
              ],
            ),
          );
        }),
        const Divider(height: 20),

        Text('Diskon', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        SegmentedButton<DiscountType>(
          segments: const <ButtonSegment<DiscountType>>[
            ButtonSegment<DiscountType>(
              value: DiscountType.none,
              label: Text('Tanpa'),
            ),
            ButtonSegment<DiscountType>(
              value: DiscountType.nominal,
              label: Text('Nominal (Rp)'),
            ),
            ButtonSegment<DiscountType>(
              value: DiscountType.percent,
              label: Text('Persen (%)'),
            ),
          ],
          selected: <DiscountType>{cart.discountType},
          onSelectionChanged: (sel) {
            _discountController.clear();
            _onDiscountChanged(sel.first, '');
          },
        ),
        if (cart.discountType != DiscountType.none) ...<Widget>[
          const SizedBox(height: 10),
          if (cart.discountType == DiscountType.nominal)
            AppCurrencyField(
              controller: _discountController,
              label: 'Nominal Diskon',
              onAmountChanged: (val) => ref
                  .read(cashierCartProvider.notifier)
                  .setDiscount(DiscountType.nominal, val),
            )
          else
            AppTextField(
              controller: _discountController,
              label: 'Persentase Diskon (%)',
              hintText: '0 - 100',
              keyboardType: TextInputType.number,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.digitsOnly,
              ],
              onChanged: (v) => _onDiscountChanged(DiscountType.percent, v),
            ),
        ],
        const SizedBox(height: 12),

        Row(
          children: <Widget>[
            Expanded(
              child: AppTextField(
                controller: _customerController,
                label: 'Pelanggan (Opsional)',
                onChanged: (_) => _updateOrderInfo(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppTextField(
                controller: _tableController,
                label: 'No. Meja (Opsional)',
                onChanged: (_) => _updateOrderInfo(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AppTextField(
          controller: _notesController,
          label: 'Catatan Pesanan (Opsional)',
          onChanged: (_) => _updateOrderInfo(),
        ),
        const SizedBox(height: 14),

        if (calcError != null)
          AppStatusIndicator(label: calcError, tone: AppStatusTone.error)
        else if (calc != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: <Widget>[
                  _SummaryRow(
                    label: 'Subtotal',
                    value: CurrencyFormatter.format(calc.subtotal),
                  ),
                  if (calc.discountAmount > 0) ...<Widget>[
                    const SizedBox(height: 6),
                    _SummaryRow(
                      label: 'Diskon',
                      value:
                          '-${CurrencyFormatter.format(calc.discountAmount)}',
                    ),
                  ],
                  if (config.taxEnabled) ...<Widget>[
                    const SizedBox(height: 6),
                    _SummaryRow(
                      label: config.taxDisplayLabel,
                      value: CurrencyFormatter.format(calc.taxAmount),
                    ),
                  ],
                  const Divider(height: 16),
                  _SummaryRow(
                    label: 'Grand Total',
                    value: CurrencyFormatter.format(calc.grandTotal),
                    isBold: true,
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        AppPrimaryButton(
          label: 'Bayar Tunai (Cash)',
          icon: Icons.payments_outlined,
          onPressed: calc == null
              ? null
              : () {
                  Navigator.of(context).pop();
                  showCashPaymentSheet(context);
                },
        ),
        const SizedBox(height: 10),
        AppSecondaryButton(
          label: 'QRIS Simulasi',
          icon: Icons.qr_code_2,
          onPressed: calc == null
              ? null
              : () {
                  final router = GoRouter.of(context);
                  Navigator.of(context).pop();
                  router.push(RoutePaths.qrisSimulation);
                },
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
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
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}
