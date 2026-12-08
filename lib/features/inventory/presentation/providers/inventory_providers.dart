import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/providers/database_provider.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../finance/presentation/providers/finance_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../data/repositories/inventory_repository.dart';
import '../../domain/entities/inventory_entities.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(
    appDatabase: ref.watch(appDatabaseProvider),
    auditLogService: ref.watch(auditLogServiceProvider),
  );
});

class _IngredientSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

class _LowStockFilterNotifier extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

class _StockMovementTypeFilterNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setType(String? value) => state = value;
}

final ingredientSearchQueryProvider =
    NotifierProvider<_IngredientSearchNotifier, String>(
      _IngredientSearchNotifier.new,
    );

final lowStockFilterProvider = NotifierProvider<_LowStockFilterNotifier, bool>(
  _LowStockFilterNotifier.new,
);

final stockMovementTypeFilterProvider =
    NotifierProvider<_StockMovementTypeFilterNotifier, String?>(
      _StockMovementTypeFilterNotifier.new,
    );

final ingredientsProvider = FutureProvider<List<IngredientEntity>>((ref) async {
  final search = ref.watch(ingredientSearchQueryProvider);
  final lowStockOnly = ref.watch(lowStockFilterProvider);
  return ref
      .watch(inventoryRepositoryProvider)
      .getIngredients(searchQuery: search, lowStockOnly: lowStockOnly);
});

final suppliersProvider = FutureProvider<List<SupplierEntity>>((ref) async {
  return ref.watch(inventoryRepositoryProvider).getSuppliers();
});

final purchasesProvider = FutureProvider<List<PurchaseEntity>>((ref) async {
  return ref.watch(inventoryRepositoryProvider).getPurchases();
});

final stockMovementsProvider = FutureProvider<List<StockMovementEntity>>((
  ref,
) async {
  final itemType = ref.watch(stockMovementTypeFilterProvider);
  return ref
      .watch(inventoryRepositoryProvider)
      .getStockMovements(itemType: itemType);
});

final productRecipeProvider =
    FutureProvider.family<List<ProductRecipeItemEntity>, String>((
      ref,
      productId,
    ) async {
      return ref.watch(inventoryRepositoryProvider).getProductRecipe(productId);
    });

final lowStockAlertCountProvider = FutureProvider<int>((ref) async {
  return ref.watch(inventoryRepositoryProvider).getLowStockCount();
});

void invalidateInventoryProviders(WidgetRef ref) {
  ref.invalidate(ingredientsProvider);
  ref.invalidate(suppliersProvider);
  ref.invalidate(purchasesProvider);
  ref.invalidate(stockMovementsProvider);
  ref.invalidate(lowStockAlertCountProvider);
  ref.invalidate(productsProvider);
  ref.invalidate(cashierProductsProvider);
  invalidateFinanceProviders(ref);
}
