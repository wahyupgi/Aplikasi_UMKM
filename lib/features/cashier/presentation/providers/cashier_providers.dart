import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/entities/cart_models.dart';
import '../../domain/services/pos_calculator.dart';

/// Mengelola konfigurasi aktif kasir (pajak & mode aktual/simulasi).
class PosConfigNotifier extends Notifier<PosConfig> {
  @override
  PosConfig build() {
    Future<void>.microtask(reload);
    return const PosConfig(
      taxEnabled: true,
      taxLabel: AppConstants.defaultTaxLabel,
      taxRateBps: AppConstants.defaultTaxRateBps,
      isSimulationMode: false,
    );
  }

  Future<void> reload() async {
    final appDb = ref.read(appDatabaseProvider);
    final taxEnabledRaw = await appDb.getSetting(SettingKeys.taxEnabled);
    final taxLabelRaw = await appDb.getSetting(SettingKeys.taxLabel);
    final taxRateRaw = await appDb.getSetting(SettingKeys.taxRateBps);
    final modeRaw = await appDb.getSetting(SettingKeys.transactionMode);
    if (!ref.mounted) return;

    state = PosConfig(
      taxEnabled: taxEnabledRaw != 'false',
      taxLabel: (taxLabelRaw == null || taxLabelRaw.trim().isEmpty)
          ? AppConstants.defaultTaxLabel
          : taxLabelRaw.trim(),
      taxRateBps:
          int.tryParse(taxRateRaw ?? '') ?? AppConstants.defaultTaxRateBps,
      isSimulationMode: modeRaw == AppConstants.modeDemo,
    );
  }

  Future<void> setSimulationMode(bool isSimulation) async {
    state = PosConfig(
      taxEnabled: state.taxEnabled,
      taxLabel: state.taxLabel,
      taxRateBps: state.taxRateBps,
      isSimulationMode: isSimulation,
    );
    await ref
        .read(appDatabaseProvider)
        .setSetting(
          SettingKeys.transactionMode,
          isSimulation ? AppConstants.modeDemo : AppConstants.modeReal,
          updatedAtIso: DateFormatter.nowIsoUtc(),
        );
  }
}

final posConfigProvider = NotifierProvider<PosConfigNotifier, PosConfig>(
  PosConfigNotifier.new,
);

/// State keranjang kasir aktif.
class CashierCartState {
  const CashierCartState({
    this.items = const <CartItem>[],
    this.discountType = DiscountType.none,
    this.discountValue = 0,
    this.customerName = '',
    this.tableNumber = '',
    this.orderNotes = '',
  });

  final List<CartItem> items;
  final DiscountType discountType;
  final int discountValue;
  final String customerName;
  final String tableNumber;
  final String orderNotes;

  int get totalItems => items.fold(0, (sum, item) => sum + item.quantity);

  int quantityOf(String productId) {
    for (final item in items) {
      if (item.product.id == productId) return item.quantity;
    }
    return 0;
  }

  PosCalculationResult? tryCalculate(PosConfig config) {
    if (items.isEmpty) return null;
    try {
      return PosCalculator.calculate(
        items: items,
        discountType: discountType,
        discountValue: discountValue,
        taxEnabled: config.taxEnabled,
        taxRateBps: config.taxRateBps,
      );
    } catch (_) {
      return null;
    }
  }

  CashierCartState copyWith({
    List<CartItem>? items,
    DiscountType? discountType,
    int? discountValue,
    String? customerName,
    String? tableNumber,
    String? orderNotes,
  }) {
    return CashierCartState(
      items: items ?? this.items,
      discountType: discountType ?? this.discountType,
      discountValue: discountValue ?? this.discountValue,
      customerName: customerName ?? this.customerName,
      tableNumber: tableNumber ?? this.tableNumber,
      orderNotes: orderNotes ?? this.orderNotes,
    );
  }
}

class CashierCartNotifier extends Notifier<CashierCartState> {
  @override
  CashierCartState build() => const CashierCartState();

  void addProduct(ProductEntity product) {
    final existingIndex = state.items.indexWhere(
      (item) => item.product.id == product.id,
    );
    if (existingIndex == -1) {
      state = state.copyWith(
        items: <CartItem>[
          ...state.items,
          CartItem(product: product, quantity: 1),
        ],
      );
      return;
    }
    final updated = List<CartItem>.from(state.items);
    final current = updated[existingIndex];
    updated[existingIndex] = current.copyWith(quantity: current.quantity + 1);
    state = state.copyWith(items: updated);
  }

  void increment(String productId) {
    final updated = state.items.map((item) {
      if (item.product.id != productId) return item;
      return item.copyWith(quantity: item.quantity + 1);
    }).toList();
    state = state.copyWith(items: updated);
  }

  void decrement(String productId) {
    final updated = <CartItem>[];
    for (final item in state.items) {
      if (item.product.id != productId) {
        updated.add(item);
      } else if (item.quantity > 1) {
        updated.add(item.copyWith(quantity: item.quantity - 1));
      }
    }
    state = state.copyWith(items: updated);
  }

  void removeItem(String productId) {
    state = state.copyWith(
      items: state.items.where((item) => item.product.id != productId).toList(),
    );
  }

  void setDiscount(DiscountType type, int value) {
    state = state.copyWith(discountType: type, discountValue: value);
  }

  void setOrderInfo({
    String? customerName,
    String? tableNumber,
    String? orderNotes,
  }) {
    state = state.copyWith(
      customerName: customerName,
      tableNumber: tableNumber,
      orderNotes: orderNotes,
    );
  }

  void clearCart() {
    state = const CashierCartState();
  }
}

final cashierCartProvider =
    NotifierProvider<CashierCartNotifier, CashierCartState>(
      CashierCartNotifier.new,
    );

class _CashierSearchNotifier extends Notifier<String> {
  @override
  String build() => '';
  void setQuery(String value) => state = value;
}

class _CashierCategoryNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void setCategory(String? categoryId) => state = categoryId;
}

final cashierSearchQueryProvider =
    NotifierProvider<_CashierSearchNotifier, String>(
      _CashierSearchNotifier.new,
    );

final cashierCategoryIdProvider =
    NotifierProvider<_CashierCategoryNotifier, String?>(
      _CashierCategoryNotifier.new,
    );

final cashierProductsProvider = FutureProvider<List<ProductEntity>>((
  ref,
) async {
  final search = ref.watch(cashierSearchQueryProvider);
  final categoryId = ref.watch(cashierCategoryIdProvider);
  return ref
      .watch(productRepositoryProvider)
      .getProducts(
        searchQuery: search,
        categoryId: categoryId,
        includeInactive: false,
      );
});
