import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/providers/app_bootstrap_provider.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/services/pin_service.dart';
import '../providers/auth_providers.dart';

/// Halaman pengaturan PIN lokal 6 digit: aktifkan, ubah, atau nonaktifkan PIN.
class PinSettingsPage extends ConsumerStatefulWidget {
  const PinSettingsPage({super.key});

  @override
  ConsumerState<PinSettingsPage> createState() => _PinSettingsPageState();
}

class _PinSettingsPageState extends ConsumerState<PinSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _currentPinController = TextEditingController();
  final _newPinController = TextEditingController();
  final _confirmPinController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _currentPinController.dispose();
    _newPinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _enablePin() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    if (_newPinController.text != _confirmPinController.text) {
      AppSnackbar.showError(context, 'Konfirmasi PIN tidak cocok');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(pinServiceProvider).setNewPin(_newPinController.text);
      ref.read(appBootstrapProvider.notifier).setPinEnabled(true);
      if (!mounted) return;
      AppSnackbar.showSuccess(context, 'PIN keamanan 6 digit diaktifkan.');
      Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _changePin() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    if (_newPinController.text != _confirmPinController.text) {
      AppSnackbar.showError(context, 'Konfirmasi PIN baru tidak cocok');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final result = await ref
          .read(pinServiceProvider)
          .changePin(
            currentPin: _currentPinController.text,
            newPin: _newPinController.text,
          );
      if (!mounted) return;
      _handleVerifyFailureOrSuccess(
        result,
        successMessage: 'PIN keamanan berhasil diubah.',
      );
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _disablePin() async {
    final currentError = Validators.sixDigitPin(_currentPinController.text);
    if (currentError != null) {
      AppSnackbar.showError(context, 'Masukkan PIN saat ini (6 digit angka)');
      return;
    }

    final confirmed = await showAppConfirmationDialog(
      context,
      title: 'Nonaktifkan PIN Keamanan?',
      message: 'Aplikasi akan terbuka langsung tanpa meminta PIN 6 digit.',
      confirmLabel: 'Nonaktifkan',
      isDestructive: true,
    );
    if (!confirmed || !mounted || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      final result = await ref
          .read(pinServiceProvider)
          .disablePin(currentPin: _currentPinController.text);
      if (!mounted) return;
      if (result.isSuccess) {
        ref.read(appBootstrapProvider.notifier).setPinEnabled(false);
        AppSnackbar.showSuccess(context, 'PIN keamanan dinonaktifkan.');
        Navigator.of(context).pop();
      } else {
        _handleVerifyFailureOrSuccess(result, successMessage: '');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _handleVerifyFailureOrSuccess(
    PinVerifyResult result, {
    required String successMessage,
  }) {
    switch (result.status) {
      case PinVerifyStatus.success:
        AppSnackbar.showSuccess(context, successMessage);
        Navigator.of(context).pop();
      case PinVerifyStatus.invalidPin:
        AppSnackbar.showError(
          context,
          'PIN saat ini salah. Sisa percobaan: ${result.remainingAttempts}',
        );
      case PinVerifyStatus.lockedOut:
        AppSnackbar.showError(
          context,
          'Terlalu banyak percobaan gagal. Coba lagi dalam ${result.lockoutRemaining.inSeconds.clamp(1, 3600)} detik.',
        );
      case PinVerifyStatus.notConfigured:
        ref.read(appBootstrapProvider.notifier).setPinEnabled(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinEnabled = ref.watch(appBootstrapProvider).pinEnabled;
    final pinFormatters = <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(AppConstants.pinLength),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan PIN Lokal')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Status PIN Keamanan',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            pinEnabled
                                ? 'PIN 6 digit aktif dan terenkripsi di penyimpanan aman perangkat.'
                                : 'PIN belum diaktifkan.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    AppStatusIndicator(
                      label: pinEnabled ? 'Aktif' : 'Nonaktif',
                      tone: pinEnabled
                          ? AppStatusTone.success
                          : AppStatusTone.neutral,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      pinEnabled ? 'Ubah PIN' : 'Aktifkan PIN 6 Digit',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (pinEnabled) ...<Widget>[
                      AppTextField(
                        controller: _currentPinController,
                        label: 'PIN Saat Ini',
                        hintText: '6 digit angka',
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: pinFormatters,
                        validator: Validators.sixDigitPin,
                      ),
                      const SizedBox(height: 12),
                    ],
                    AppTextField(
                      controller: _newPinController,
                      label: pinEnabled ? 'PIN Baru' : 'PIN 6 Digit',
                      hintText: 'Masukkan 6 digit angka',
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      validator: Validators.sixDigitPin,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _confirmPinController,
                      label: 'Konfirmasi PIN',
                      hintText: 'Ulangi 6 digit angka',
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: pinFormatters,
                      validator: Validators.sixDigitPin,
                    ),
                    const SizedBox(height: 16),
                    AppPrimaryButton(
                      label: pinEnabled
                          ? 'Simpan Perubahan PIN'
                          : 'Aktifkan PIN',
                      icon: Icons.lock_outline,
                      isLoading: _isSaving,
                      onPressed: pinEnabled ? _changePin : _enablePin,
                    ),
                    if (pinEnabled) ...<Widget>[
                      const SizedBox(height: 10),
                      AppSecondaryButton(
                        label: 'Nonaktifkan PIN',
                        icon: Icons.lock_open_outlined,
                        isDestructive: true,
                        onPressed: _isSaving ? null : _disablePin,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
