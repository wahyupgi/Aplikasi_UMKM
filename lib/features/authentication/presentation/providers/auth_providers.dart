import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/database_provider.dart';
import '../../data/datasources/secure_key_value_store.dart';
import '../../domain/services/pin_service.dart';

/// Provider penyimpanan aman (dapat di-override dengan [InMemorySecureStore] di test).
final secureStoreProvider = Provider<SecureKeyValueStore>((ref) {
  return FlutterSecureStorageStore();
});

/// Provider layanan PIN lokal 6 digit.
final pinServiceProvider = Provider<PinService>((ref) {
  return PinService(
    secureStore: ref.watch(secureStoreProvider),
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});
