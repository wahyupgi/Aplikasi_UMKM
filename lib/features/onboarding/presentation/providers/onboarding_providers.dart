import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/database_provider.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/repositories/onboarding_repository.dart';
import '../../domain/entities/business_profile.dart';

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return OnboardingRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
    pinService: ref.watch(pinServiceProvider),
  );
});

final businessProfileProvider = FutureProvider<BusinessProfile?>((ref) async {
  return ref.watch(onboardingRepositoryProvider).getBusinessProfile();
});
