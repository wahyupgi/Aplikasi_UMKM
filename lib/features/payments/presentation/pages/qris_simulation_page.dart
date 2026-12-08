import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/id_generator.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../finance/presentation/providers/finance_providers.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../../transactions/domain/entities/transaction_entities.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../domain/entities/payment_session_entity.dart';

/// Halaman Pembayaran QRIS Dummy / Simulasi Lokal menggunakan `qr_flutter`.
/// Tidak pernah terhubung ke bank/payment gateway dan tidak memengaruhi laporan aktual.
class QrisSimulationPage extends ConsumerStatefulWidget {
  const QrisSimulationPage({super.key});

  @override
  ConsumerState<QrisSimulationPage> createState() => _QrisSimulationPageState();
}

class _QrisSimulationPageState extends ConsumerState<QrisSimulationPage> {
  final String _idempotencyKey = IdGenerator.newUuid();
  PaymentSessionEntity? _session;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_createInitialSession);
  }

  Future<void> _createInitialSession() async {
    final cart = ref.read(cashierCartProvider);
    final config = ref.read(posConfigProvider);
    final calc = cart.tryCalculate(config);
    if (calc == null) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Keranjang belanja kosong atau tidak valid.';
        });
      }
      return;
    }

    try {
      final session = await ref
          .read(paymentSessionRepositoryProvider)
          .createSession(amount: calc.grandTotal);
      if (!mounted) return;
      setState(() {
        _session = session;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  Future<void> _regenerateQr() async {
    final currentSession = _session;
    if (currentSession == null || _isSubmitting) return;

    setState(() => _isLoading = true);
    try {
      final next = await ref
          .read(paymentSessionRepositoryProvider)
          .regenerateSession(
            previousSessionId: currentSession.id,
            amount: currentSession.amount,
          );
      if (!mounted) return;
      setState(() {
        _session = next;
        _isLoading = false;
      });
      AppSnackbar.showInfo(context, 'QR Simulasi baru berhasil dibuat.');
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        AppSnackbar.showError(context, e.toString());
      }
    }
  }

  Future<void> _simulateSuccess() async {
    final session = _session;
    if (session == null || _isSubmitting) return;

    final cart = ref.read(cashierCartProvider);
    final config = ref.read(posConfigProvider);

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
              paymentMethod: AppConstants.paymentMethodQrisSimulation,
              amountReceived: session.amount,
              isSimulation: true,
              customerName: cart.customerName,
              tableNumber: cart.tableNumber,
              orderNotes: cart.orderNotes,
              paymentSessionId: session.id,
            ),
          );

      ref.read(cashierCartProvider.notifier).clearCart();
      ref.invalidate(transactionsListProvider);
      ref.read(financeDataVersionProvider.notifier).bump();

      if (!mounted) return;
      context.pushReplacement(RoutePaths.receiptPath(detail.transaction.id));
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _cancelPayment() async {
    final session = _session;
    if (session != null && !_isSubmitting) {
      await ref
          .read(paymentSessionRepositoryProvider)
          .cancelSession(session.id);
    }
    if (mounted) {
      AppSnackbar.showInfo(context, 'Pembayaran QRIS simulasi dibatalkan.');
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final businessName =
        ref.watch(businessProfileProvider).value?.businessName ??
        AppConstants.appName;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('QRIS Simulasi')),
      body: _isLoading
          ? const AppLoadingState(message: 'Membuat QR Simulasi...')
          : _errorMessage != null || _session == null
          ? AppErrorState(
              message: _errorMessage ?? 'Gagal membuat sesi QRIS simulasi.',
              onRetry: _createInitialSession,
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: <Widget>[
                        const AppStatusIndicator(
                          label: 'QRIS SIMULASI',
                          tone: AppStatusTone.simulation,
                          icon: Icons.science_outlined,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Bukan QRIS pembayaran asli',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Hanya untuk simulasi alur pembayaran. Transaksi ini tidak menerima uang asli dan dicatat terpisah dari laporan keuangan aktual.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: <Widget>[
                        Text(businessName, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          CurrencyFormatter.format(_session!.amount),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Ref: ${_session!.referenceCode}',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        AppStatusIndicator(
                          label: 'Status: ${_session!.status}',
                          tone: AppStatusTone.warning,
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: QrImageView(
                            data: _session!.qrPayload,
                            version: QrVersions.auto,
                            size: 210,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _session!.qrPayload,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppPrimaryButton(
                  label: 'Simulasikan Pembayaran Berhasil',
                  icon: Icons.check_circle_outline,
                  isLoading: _isSubmitting,
                  onPressed: _simulateSuccess,
                ),
                const SizedBox(height: 10),
                AppSecondaryButton(
                  label: 'Generate Ulang QR',
                  icon: Icons.refresh,
                  onPressed: _isSubmitting ? null : _regenerateQr,
                ),
                const SizedBox(height: 10),
                AppSecondaryButton(
                  label: 'Batalkan Pembayaran',
                  icon: Icons.cancel_outlined,
                  isDestructive: true,
                  onPressed: _isSubmitting ? null : _cancelPayment,
                ),
              ],
            ),
    );
  }
}
