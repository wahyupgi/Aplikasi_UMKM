import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/local_image_service.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../data/repositories/category_repository.dart';
import '../../data/repositories/product_repository.dart';
import '../../domain/entities/category_entity.dart';
import '../../domain/entities/product_entity.dart';

final localImageServiceProvider = Provider<LocalImageService>((ref) {
  return LocalImageService();
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

class _SearchQueryNotifier extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

class _SelectedCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setCategory(String? categoryId) => state = categoryId;
}

class _ShowInactiveNotifier extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
  void setValue(bool value) => state = value;
}

final productSearchQueryProvider =
    NotifierProvider<_SearchQueryNotifier, String>(_SearchQueryNotifier.new);

final selectedCategoryIdProvider =
    NotifierProvider<_SelectedCategoryNotifier, String?>(
      _SelectedCategoryNotifier.new,
    );

final showInactiveProductsProvider =
    NotifierProvider<_ShowInactiveNotifier, bool>(_ShowInactiveNotifier.new);

final categoriesProvider = FutureProvider<List<CategoryEntity>>((ref) async {
  return ref
      .watch(categoryRepositoryProvider)
      .getCategories(includeInactive: true);
});

final productsProvider = FutureProvider<List<ProductEntity>>((ref) async {
  final search = ref.watch(productSearchQueryProvider);
  final categoryId = ref.watch(selectedCategoryIdProvider);
  final includeInactive = ref.watch(showInactiveProductsProvider);
  return ref
      .watch(productRepositoryProvider)
      .getProducts(
        searchQuery: search,
        categoryId: categoryId,
        includeInactive: includeInactive,
      );
});

final demoDataLoadedProvider = FutureProvider<bool>((ref) async {
  final value = await ref.watch(
    appSettingProvider(SettingKeys.demoDataLoaded).future,
  );
  return value == 'true';
});
