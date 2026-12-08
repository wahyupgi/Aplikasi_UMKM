import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../shared/providers/app_bootstrap_provider.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../domain/services/pin_service.dart';
import '../providers/auth_providers.dart';

/// Layar kunci PIN lokal 6 digit sebelum masuk ke Dashboard UsahaFlow.
class PinLockPage extends ConsumerStatefulWidget {
  const PinLockPage({super.key});

  @override
  ConsumerState<PinLockPage> createState() => _PinLockPageState();
}

class _PinLockPageState extends ConsumerState<PinLockPage> {
  String _enteredPin = '';
  String? _errorMessage;
  bool _isVerifying = false;
  int _lockoutSeconds = 0;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_checkInitialLockout);
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkInitialLockout() async {
    final remaining = await ref.read(pinServiceProvider).getRemainingLockout();
    if (!mounted || remaining == null) return;
    _startLockoutCountdown(remaining.inSeconds.clamp(1, 3600));
  }

  void _startLockoutCountdown(int seconds) {
    _countdownTimer?.cancel();
    setState(() {
      _lockoutSeconds = seconds;
      _enteredPin = '';
      _errorMessage =
          'Terlalu banyak percobaan gagal. Tunggu $_lockoutSeconds detik.';
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockoutSeconds <= 1) {
        timer.cancel();
        setState(() {
          _lockoutSeconds = 0;
          _errorMessage = null;
        });
      } else {
        setState(() {
          _lockoutSeconds -= 1;
          _errorMessage =
              'Terlalu banyak percobaan gagal. Tunggu $_lockoutSeconds detik.';
        });
      }
    });
  }

  Future<void> _onDigitTap(String digit) async {
    if (_isVerifying || _lockoutSeconds > 0) return;
    if (_enteredPin.length >= AppConstants.pinLength) return;

    final nextPin = '$_enteredPin$digit';
    setState(() {
      _enteredPin = nextPin;
      _errorMessage = null;
    });

    if (nextPin.length == AppConstants.pinLength) {
      await _verify(nextPin);
    }
  }

  void _onBackspace() {
    if (_isVerifying || _enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _errorMessage = null;
    });
  }

  Future<void> _verify(String pin) async {
    setState(() => _isVerifying = true);
    try {
      final result = await ref.read(pinServiceProvider).verifyPin(pin);
      if (!mounted) return;
      switch (result.status) {
        case PinVerifyStatus.success:
          ref.read(appBootstrapProvider.notifier).markUnlocked();
          return;
        case PinVerifyStatus.invalidPin:
          setState(() {
            _enteredPin = '';
            _errorMessage =
                'PIN salah. Sisa percobaan: ${result.remainingAttempts}';
          });
        case PinVerifyStatus.lockedOut:
          final secs = result.lockoutRemaining.inSeconds.clamp(1, 3600);
          _startLockoutCountdown(secs);
        case PinVerifyStatus.notConfigured:
          ref.read(appBootstrapProvider.notifier).setPinEnabled(false);
      }
    } finally {
      if (mounted) {
        setState(() => _isVerifying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(businessProfileProvider);
    final businessName =
        profileAsync.value?.businessName ?? AppConstants.appName;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.lock_outline,
                      size: 36,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    businessName,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Masukkan 6 digit PIN keamanan untuk membuka aplikasi',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List<Widget>.generate(AppConstants.pinLength, (
                      index,
                    ) {
                      final isFilled = index < _enteredPin.length;
                      return Container(
                        width: 18,
                        height: 18,
                        margin: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isFilled
                              ? colorScheme.primary
                              : Colors.transparent,
                          border: Border.all(
                            color: _errorMessage != null
                                ? colorScheme.error
                                : colorScheme.primary,
                            width: 1.8,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 36,
                    child: Center(
                      child: _isVerifying
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : _errorMessage != null
                          ? AppStatusIndicator(
                              label: _errorMessage!,
                              tone: AppStatusTone.error,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _PinKeypad(
                    enabled: !_isVerifying && _lockoutSeconds == 0,
                    onDigitTap: _onDigitTap,
                    onBackspace: _onBackspace,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.enabled,
    required this.onDigitTap,
    required this.onBackspace,
  });

  final bool enabled;
  final ValueChanged<String> onDigitTap;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final rows = <List<String>>[
      <String>['1', '2', '3'],
      <String>['4', '5', '6'],
      <String>['7', '8', '9'],
      <String>['', '0', 'BACK'],
    ];

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: row.map((key) {
              if (key.isEmpty) {
                return const SizedBox(width: 72, height: 56);
              }
              if (key == 'BACK') {
                return SizedBox(
                  width: 72,
                  height: 56,
                  child: IconButton(
                    onPressed: enabled ? onBackspace : null,
                    icon: const Icon(Icons.backspace_outlined),
                    tooltip: 'Hapus',
                  ),
                );
              }
              return SizedBox(
                width: 72,
                height: 56,
                child: OutlinedButton(
                  onPressed: enabled ? () => onDigitTap(key) : null,
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: Text(key),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
