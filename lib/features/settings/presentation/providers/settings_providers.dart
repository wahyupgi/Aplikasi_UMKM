import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../../transactions/presentation/providers/transaction_providers.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/entities/settings_entities.dart';
import '../../domain/services/backup_restore_service.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
    pinService: ref.watch(pinServiceProvider),
  );
});

final backupRestoreServiceProvider = Provider<BackupRestoreService>((ref) {
  return BackupRestoreService(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

final appPreferencesProvider = FutureProvider<AppPreferences>((ref) async {
  return ref.watch(settingsRepositoryProvider).getPreferences();
});

/// Menyegarkan seluruh state data aplikasi setelah proses Restore atau Reset Data.
Future<void> invalidateAllAppDataProviders(WidgetRef ref) async {
  ref.invalidate(businessProfileProvider);
  ref.invalidate(appPreferencesProvider);
  ref.invalidate(demoDataLoadedProvider);
  ref.invalidate(appSettingProvider(SettingKeys.demoDataLoaded));
  ref.invalidate(databaseHealthProvider);
  ref.invalidate(categoriesProvider);
  ref.invalidate(transactionsListProvider);
  ref.read(cashierCartProvider.notifier).clearCart();
  invalidateInventoryProviders(ref);
  await ref.read(posConfigProvider.notifier).reload();
}
