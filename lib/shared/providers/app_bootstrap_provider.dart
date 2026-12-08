import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../../features/onboarding/presentation/providers/onboarding_providers.dart';

/// Status kesiapan awal aplikasi (Onboarding & Kunci PIN Lokal).
class AppBootstrapState {
  const AppBootstrapState({
    required this.isLoading,
    required this.onboardingCompleted,
    required this.pinEnabled,
    required this.isUnlocked,
  });

  const AppBootstrapState.loading()
    : isLoading = true,
      onboardingCompleted = false,
      pinEnabled = false,
      isUnlocked = false;

  final bool isLoading;
  final bool onboardingCompleted;
  final bool pinEnabled;
  final bool isUnlocked;

  AppBootstrapState copyWith({
    bool? isLoading,
    bool? onboardingCompleted,
    bool? pinEnabled,
    bool? isUnlocked,
  }) {
    return AppBootstrapState(
      isLoading: isLoading ?? this.isLoading,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      pinEnabled: pinEnabled ?? this.pinEnabled,
      isUnlocked: isUnlocked ?? this.isUnlocked,
    );
  }
}

class AppBootstrapNotifier extends Notifier<AppBootstrapState> {
  @override
  AppBootstrapState build() {
    Future<void>.microtask(reload);
    return const AppBootstrapState.loading();
  }

  Future<void> reload() async {
    final onboardingRepo = ref.read(onboardingRepositoryProvider);
    final pinService = ref.read(pinServiceProvider);

    final onboardingCompleted = await onboardingRepo.isOnboardingCompleted();
    final pinEnabled = await pinService.isPinEnabled();
    if (!ref.mounted) return;

    state = AppBootstrapState(
      isLoading: false,
      onboardingCompleted: onboardingCompleted,
      pinEnabled: pinEnabled,
      isUnlocked: !pinEnabled,
    );
  }

  void markOnboardingCompleted({required bool pinEnabled}) {
    state = AppBootstrapState(
      isLoading: false,
      onboardingCompleted: true,
      pinEnabled: pinEnabled,
      isUnlocked: true,
    );
  }

  void markUnlocked() {
    state = state.copyWith(isUnlocked: true);
  }

  void setPinEnabled(bool enabled) {
    state = state.copyWith(pinEnabled: enabled, isUnlocked: true);
  }
}

final appBootstrapProvider =
    NotifierProvider<AppBootstrapNotifier, AppBootstrapState>(
      AppBootstrapNotifier.new,
    );

/// Listenable untuk memberi tahu GoRouter saat status bootstrap berubah.
class _BootstrapRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final routerRefreshProvider = Provider<Listenable>((ref) {
  final notifier = _BootstrapRefreshNotifier();
  ref.listen<AppBootstrapState>(appBootstrapProvider, (_, _) {
    notifier.trigger();
  });
  ref.onDispose(notifier.dispose);
  return notifier;
});
