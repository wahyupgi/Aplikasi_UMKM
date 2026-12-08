import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../providers/cashier_providers.dart';
import '../widgets/cart_checkout_sheet.dart';

/// Halaman Kasir (POS) — cepat, grid produk, keranjang, dan mode Aktual/Simulasi.
class CashierPage extends ConsumerStatefulWidget {
  const CashierPage({super.key});

  @override
  ConsumerState<CashierPage> createState() => _CashierPageState();
}

class _CashierPageState extends ConsumerState<CashierPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _toggleSimulationMode(bool currentIsSim) async {
    await ref.read(posConfigProvider.notifier).setSimulationMode(!currentIsSim);
    if (!mounted) return;
    AppSnackbar.showInfo(
      context,
      !currentIsSim
          ? 'Mode Simulasi aktif (transaksi tidak memengaruhi laporan aktual).'
          : 'Mode Aktual aktif.',
    );
  }

  void _addProductToCart(
    ProductEntity product,
    int inCartQty,
    bool isSimulationMode,
  ) {
    if (!isSimulationMode &&
        product.isDirectStock &&
        (inCartQty + 1) * FixedPointMath.scale > product.stockQtyMilli) {
      AppSnackbar.showError(context, 'Stok "${product.name}" tidak mencukupi.');
      return;
    }
    ref.read(cashierCartProvider.notifier).addProduct(product);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(posConfigProvider);
    final cart = ref.watch(cashierCartProvider);
    final productsAsync = ref.watch(cashierProductsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final selectedCategoryId = ref.watch(cashierCategoryIdProvider);
    final calc = cart.tryCalculate(config);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.navCashier),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: ActionChip(
              avatar: Icon(
                config.isSimulationMode
                    ? Icons.science_outlined
                    : Icons.verified_outlined,
                size: 16,
              ),
              label: Text(config.isSimulationMode ? 'Simulasi' : 'Aktual'),
              onPressed: () => _toggleSimulationMode(config.isSimulationMode),
            ),
          ),
          IconButton(
            tooltip: 'Riwayat Transaksi',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push(RoutePaths.transactions),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (config.isSimulationMode)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.08),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: const AppStatusIndicator(
                label: 'Mode Simulasi Aktif — Stok & Laporan Aktual Aman',
                tone: AppStatusTone.simulation,
                icon: Icons.science_outlined,
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppTextField(
              controller: _searchController,
              label: 'Cari menu / produk',
              hintText: 'Ketik nama produk...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        ref
                            .read(cashierSearchQueryProvider.notifier)
                            .setQuery('');
                        setState(() {});
                      },
                    )
                  : null,
              onChanged: (value) {
                ref.read(cashierSearchQueryProvider.notifier).setQuery(value);
                setState(() {});
              },
            ),
          ),
          categoriesAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (categories) {
              if (categories.isEmpty) return const SizedBox.shrink();
              return SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: const Text('Semua'),
                        selected: selectedCategoryId == null,
                        onSelected: (_) => ref
                            .read(cashierCategoryIdProvider.notifier)
                            .setCategory(null),
                      ),
                    ),
                    ...categories.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(cat.name),
                          selected: selectedCategoryId == cat.id,
                          onSelected: (_) => ref
                              .read(cashierCategoryIdProvider.notifier)
                              .setCategory(
                                selectedCategoryId == cat.id ? null : cat.id,
                              ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Expanded(
            child: productsAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(cashierProductsProvider),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.point_of_sale_outlined,
                    title: 'Belum Ada Produk Siap Jual',
                    subtitle: 'Tambahkan produk terlebih dahulu pada menu Produk agar dapat dipilih di Kasir.',
                    actionLabel: 'Buka Menu Produk',
                    onAction: () => context.go(RoutePaths.products),
                  );
                }

                return LayoutBuilder(
                  builder: (context, constraints) {
                    final crossAxisCount = constraints.maxWidth >= 600 ? 3 : 2;
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        mainAxisExtent: 256,
                      ),
                      itemCount: products.length,
                      itemBuilder: (context, index) {
                        final product = products[index];
                        final inCartQty = cart.quantityOf(product.id);
                        final outOfDirectStock =
                            !config.isSimulationMode &&
                            product.isDirectStock &&
                            product.stockQtyMilli < FixedPointMath.scale;
                        final canTap = product.isAvailable && !outOfDirectStock;

                        final stockLabel = product.isDirectStock
                            ? 'Stok: ${FixedPointMath.fromMilli(product.stockQtyMilli).round()}'
                            : null;

                        return AppProductCard(
                          name: product.name,
                          sellingPrice: product.sellingPrice,
                          unit: product.unit,
                          imagePath: product.imagePath,
                          categoryName: product.categoryName,
                          stockLabel: stockLabel,
                          isAvailable: canTap,
                          cartQuantity: inCartQty,
                          onTap: () => _addProductToCart(
                            product,
                            inCartQty,
                            config.isSimulationMode,
                          ),
                          onIncrement: () => _addProductToCart(
                            product,
                            inCartQty,
                            config.isSimulationMode,
                          ),
                          onDecrement: () => ref
                              .read(cashierCartProvider.notifier)
                              .decrement(product.id),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          if (cart.items.isNotEmpty)
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '${cart.totalItems} item dipilih',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            CurrencyFormatter.format(calc?.grandTotal ?? 0),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ],
                      ),
                    ),
                    AppPrimaryButton(
                      label: 'Checkout',
                      icon: Icons.shopping_cart_checkout,
                      fullWidth: false,
                      onPressed: () => showCartCheckoutSheet(context),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
