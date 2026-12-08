import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../shared/providers/database_provider.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../domain/entities/product_entity.dart';
import '../providers/product_providers.dart';

/// Halaman daftar dan pengelolaan Produk & Kategori.
class ProductsPage extends ConsumerStatefulWidget {
  const ProductsPage({super.key});

  @override
  ConsumerState<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends ConsumerState<ProductsPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadDemoProducts() async {
    final confirmed = await showAppConfirmationDialog(
      context,
      title: 'Muat Data Contoh?',
      message: 'Menambahkan 6 produk contoh (Bakso Jumbo, Bakso Biasa, Mie Ayam, Es Teh, Es Jeruk, Air Mineral).',
      confirmLabel: 'Muat Contoh',
    );
    if (!confirmed || !mounted) return;

    await ref.read(productRepositoryProvider).loadDemoProducts();
    ref.invalidate(productsProvider);
    ref.invalidate(cashierProductsProvider);
    ref.invalidate(categoriesProvider);
    ref.invalidate(demoDataLoadedProvider);
    ref.invalidate(appSettingProvider(SettingKeys.demoDataLoaded));
    if (mounted) {
      AppSnackbar.showSuccess(context, '6 produk contoh berhasil dimuat.');
    }
  }

  Future<void> _toggleActive(ProductEntity product) async {
    await ref
        .read(productRepositoryProvider)
        .setProductActive(product.id, !product.isActive);
    ref.invalidate(productsProvider);
    ref.invalidate(cashierProductsProvider);
    ref.invalidate(lowStockAlertCountProvider);
    if (mounted) {
      AppSnackbar.showSuccess(
        context,
        product.isActive ? 'Produk dinonaktifkan.' : 'Produk diaktifkan.',
      );
    }
  }

  Future<void> _deletePermanent(ProductEntity product) async {
    final confirmed = await showAppConfirmationDialog(
      context,
      title: 'Hapus Produk Permanen?',
      message:
          'Produk "${product.name}" akan dihapus permanen. Produk yang pernah terjual tidak dapat dihapus permanen.',
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      final imagePath = await ref
          .read(productRepositoryProvider)
          .deleteProductPermanent(product.id);
      await ref.read(localImageServiceProvider).deleteImageIfExists(imagePath);
      ref.invalidate(productsProvider);
      ref.invalidate(cashierProductsProvider);
      ref.invalidate(categoriesProvider);
      ref.invalidate(lowStockAlertCountProvider);
      if (mounted) {
        AppSnackbar.showSuccess(context, 'Produk dihapus permanen.');
      }
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final selectedCategoryId = ref.watch(selectedCategoryIdProvider);
    final showInactive = ref.watch(showInactiveProductsProvider);
    final demoLoadedAsync = ref.watch(demoDataLoadedProvider);
    final demoLoaded = demoLoadedAsync.value ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.navProducts),
        actions: <Widget>[
          IconButton(
            tooltip: 'Kelola Kategori',
            icon: const Icon(Icons.category_outlined),
            onPressed: () => context.push(RoutePaths.categories),
          ),
          IconButton(
            tooltip: showInactive
                ? 'Sembunyikan Nonaktif'
                : 'Tampilkan Produk Nonaktif',
            icon: Icon(
              showInactive
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
            onPressed: () =>
                ref.read(showInactiveProductsProvider.notifier).toggle(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(RoutePaths.productForm),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Produk'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppTextField(
              controller: _searchController,
              label: 'Cari produk',
              hintText: 'Ketik nama produk...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        ref
                            .read(productSearchQueryProvider.notifier)
                            .setQuery('');
                        setState(() {});
                      },
                    )
                  : null,
              onChanged: (value) {
                ref.read(productSearchQueryProvider.notifier).setQuery(value);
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
                            .read(selectedCategoryIdProvider.notifier)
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
                              .read(selectedCategoryIdProvider.notifier)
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
                onRetry: () => ref.invalidate(productsProvider),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      AppEmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'Belum Ada Produk',
                        subtitle: 'Tambahkan menu atau barang dagangan Anda agar siap dijual di kasir.',
                        actionLabel: 'Tambah Produk',
                        onAction: () => context.push(RoutePaths.productForm),
                      ),
                      if (!demoLoaded) ...<Widget>[
                        const SizedBox(height: 8),
                        AppSecondaryButton(
                          label: 'Muat 6 Produk Contoh',
                          icon: Icons.auto_awesome_outlined,
                          fullWidth: false,
                          onPressed: _loadDemoProducts,
                        ),
                      ],
                    ],
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return _ProductListItem(
                      product: product,
                      onEdit: () => context.push(
                        '${RoutePaths.productForm}?id=${product.id}',
                      ),
                      onOpenRecipe: () => context.push(
                        RoutePaths.productRecipePath(product.id),
                      ),
                      onToggleAvailable: (val) async {
                        await ref
                            .read(productRepositoryProvider)
                            .setProductAvailable(product.id, val);
                        ref.invalidate(productsProvider);
                        ref.invalidate(cashierProductsProvider);
                      },
                      onToggleActive: () => _toggleActive(product),
                      onDelete: () => _deletePermanent(product),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductListItem extends StatelessWidget {
  const _ProductListItem({
    required this.product,
    required this.onEdit,
    required this.onOpenRecipe,
    required this.onToggleAvailable,
    required this.onToggleActive,
    required this.onDelete,
  });

  final ProductEntity product;
  final VoidCallback onEdit;
  final VoidCallback onOpenRecipe;
  final ValueChanged<bool> onToggleAvailable;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stockText = product.isDirectStock
        ? 'Stok: ${FixedPointMath.fromMilli(product.stockQtyMilli).round()} ${product.unit}'
        : null;

    return Card(
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 56,
                  height: 56,
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: product.imagePath != null
                      ? Image.file(
                          File(product.imagePath!),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.fastfood_outlined),
                        )
                      : Icon(
                          Icons.fastfood_outlined,
                          color: theme.colorScheme.primary,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        if (!product.isActive)
                          const AppStatusIndicator(
                            label: 'Nonaktif',
                            tone: AppStatusTone.error,
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${product.categoryName ?? 'Umum'} • / ${product.unit}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          CurrencyFormatter.format(product.sellingPrice),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        Text(
                          'HPP ${CurrencyFormatter.format(product.hppAmount)}',
                          style: theme.textTheme.bodySmall,
                        ),
                        if (stockText != null)
                          AppStatusIndicator(
                            label: stockText,
                            tone: product.isLowDirectStock
                                ? AppStatusTone.warning
                                : AppStatusTone.info,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Switch(
                    value: product.isAvailable,
                    onChanged: product.isActive ? onToggleAvailable : null,
                  ),
                  PopupMenuButton<String>(
                    onSelected: (action) {
                      if (action == 'edit') onEdit();
                      if (action == 'recipe') onOpenRecipe();
                      if (action == 'toggle') onToggleActive();
                      if (action == 'delete') onDelete();
                    },
                    itemBuilder: (_) => <PopupMenuEntry<String>>[
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Text('Edit Produk'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'recipe',
                        child: Text('Atur Resep & HPP'),
                      ),
                      PopupMenuItem<String>(
                        value: 'toggle',
                        child: Text(
                          product.isActive
                              ? 'Nonaktifkan Produk'
                              : 'Aktifkan Produk',
                        ),
                      ),
                      const PopupMenuItem<String>(
                        value: 'delete',
                        child: Text('Hapus Permanen'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
