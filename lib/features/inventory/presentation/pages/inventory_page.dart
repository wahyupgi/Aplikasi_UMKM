import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/route_paths.dart';
import '../../../../core/constants/unit_constants.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

/// Halaman Manajemen Bahan Baku & Stok.
class InventoryPage extends ConsumerStatefulWidget {
  const InventoryPage({super.key});

  @override
  ConsumerState<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends ConsumerState<InventoryPage> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _showIngredientForm({IngredientEntity? existing}) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final minStockController = TextEditingController(
      text: existing != null
          ? FixedPointMath.fromMilli(existing.minStockMilli).round().toString()
          : '0',
    );
    final initStockController = TextEditingController(text: '0');
    var baseUnit = existing?.baseUnit ?? UnitConstants.gram;
    var initUnitCost = 0;
    final formKey = GlobalKey<FormState>();
    var isSaving = false;

    await showAppBottomSheet<void>(
      context,
      title: existing == null ? 'Tambah Bahan Baku' : 'Edit Bahan Baku',
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppTextField(
                    controller: nameController,
                    label: 'Nama Bahan Baku *',
                    hintText: 'Contoh: Daging Sapi / Gula Pasir',
                    validator: (v) =>
                        Validators.requiredText(v, fieldName: 'Nama bahan'),
                  ),
                  const SizedBox(height: 12),
                  if (existing == null) ...<Widget>[
                    DropdownButtonFormField<String>(
                      initialValue: baseUnit,
                      decoration: const InputDecoration(
                        labelText: 'Satuan Dasar *',
                      ),
                      items: UnitConstants.baseUnits
                          .map(
                            (u) => DropdownMenuItem<String>(
                              value: u,
                              child: Text(UnitConstants.displayLabel(u)),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setSheetState(() => baseUnit = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: AppTextField(
                            controller: initStockController,
                            label: 'Stok Awal ($baseUnit)',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppTextField(
                            controller: minStockController,
                            label: 'Stok Minimum',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppCurrencyField(
                      label: 'Harga per $baseUnit (Opsional)',
                      onAmountChanged: (v) => initUnitCost = v,
                    ),
                  ] else
                    AppTextField(
                      controller: minStockController,
                      label: 'Batas Stok Minimum ($baseUnit)',
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  const SizedBox(height: 16),
                  AppPrimaryButton(
                    label: existing == null
                        ? 'Simpan Bahan'
                        : 'Simpan Perubahan',
                    isLoading: isSaving,
                    onPressed: () async {
                      if (isSaving || !formKey.currentState!.validate()) return;
                      final minVal =
                          double.tryParse(
                            minStockController.text.replaceAll(',', '.').trim(),
                          ) ??
                          0;
                      final initVal =
                          double.tryParse(
                            initStockController.text
                                .replaceAll(',', '.')
                                .trim(),
                          ) ??
                          0;
                      if (minVal < 0 || initVal < 0) {
                        AppSnackbar.showError(
                          sheetContext,
                          'Stok tidak boleh negatif',
                        );
                        return;
                      }

                      setSheetState(() => isSaving = true);
                      try {
                        final repo = ref.read(inventoryRepositoryProvider);
                        if (existing == null) {
                          await repo.createIngredient(
                            name: nameController.text,
                            baseUnit: baseUnit,
                            initialStockMilli: FixedPointMath.toMilli(initVal),
                            minStockMilli: FixedPointMath.toMilli(minVal),
                            initialUnitCostMilli:
                                initUnitCost * FixedPointMath.scale,
                          );
                        } else {
                          await repo.updateIngredient(
                            id: existing.id,
                            name: nameController.text,
                            minStockMilli: FixedPointMath.toMilli(minVal),
                          );
                        }
                        invalidateInventoryProviders(ref);
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                          AppSnackbar.showSuccess(
                            context,
                            existing == null
                                ? 'Bahan baku ditambahkan.'
                                : 'Bahan baku diperbarui.',
                          );
                        }
                      } on AppException catch (e) {
                        if (sheetContext.mounted) {
                          AppSnackbar.showError(sheetContext, e.message);
                        }
                      } finally {
                        if (sheetContext.mounted) {
                          setSheetState(() => isSaving = false);
                        }
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAdjustStockSheet(IngredientEntity ingredient) async {
    final qtyController = TextEditingController();
    final notesController = TextEditingController();
    final compatibleUnits = UnitConstants.compatibleUnitsFor(
      ingredient.baseUnit,
    );
    var selectedUnit = ingredient.baseUnit;
    var isAddition = true;
    var isSaving = false;

    await showAppBottomSheet<void>(
      context,
      title: 'Sesuaikan Stok: ${ingredient.name}',
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Stok saat ini: ${ingredient.formattedStock}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const <ButtonSegment<bool>>[
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('Tambah Stok'),
                      icon: Icon(Icons.add),
                    ),
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Kurangi Stok'),
                      icon: Icon(Icons.remove),
                    ),
                  ],
                  selected: <bool>{isAddition},
                  onSelectionChanged: (sel) =>
                      setSheetState(() => isAddition = sel.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        controller: qtyController,
                        label: 'Jumlah *',
                        hintText: 'Contoh: 500 atau 1.5',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedUnit,
                        decoration: const InputDecoration(labelText: 'Satuan'),
                        items: compatibleUnits
                            .map(
                              (u) => DropdownMenuItem<String>(
                                value: u,
                                child: Text(u),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setSheetState(() => selectedUnit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: notesController,
                  label: 'Catatan (Opsional)',
                  hintText: 'Contoh: Stok opname / bahan rusak',
                ),
                const SizedBox(height: 16),
                AppPrimaryButton(
                  label: 'Simpan Penyesuaian',
                  isLoading: isSaving,
                  onPressed: () async {
                    if (isSaving) return;
                    final qty = double.tryParse(
                      qtyController.text.replaceAll(',', '.').trim(),
                    );
                    if (qty == null || qty <= 0) {
                      AppSnackbar.showError(
                        sheetContext,
                        'Jumlah harus lebih dari nol',
                      );
                      return;
                    }
                    setSheetState(() => isSaving = true);
                    try {
                      await ref
                          .read(inventoryRepositoryProvider)
                          .adjustIngredientStock(
                            ingredientId: ingredient.id,
                            inputQuantityMilli: FixedPointMath.toMilli(qty),
                            inputUnit: selectedUnit,
                            isAddition: isAddition,
                            notes: notesController.text,
                          );
                      invalidateInventoryProviders(ref);
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                        AppSnackbar.showSuccess(
                          context,
                          'Stok bahan berhasil disesuaikan.',
                        );
                      }
                    } on AppException catch (e) {
                      if (sheetContext.mounted) {
                        AppSnackbar.showError(sheetContext, e.message);
                      }
                    } finally {
                      if (sheetContext.mounted) {
                        setSheetState(() => isSaving = false);
                      }
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ingredientsAsync = ref.watch(ingredientsProvider);
    final lowStockOnly = ref.watch(lowStockFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bahan Baku & Stok'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Pembelian Bahan Baku',
            icon: const Icon(Icons.shopping_bag_outlined),
            onPressed: () => context.push(RoutePaths.purchaseForm),
          ),
          IconButton(
            tooltip: 'Riwayat Pergerakan Stok',
            icon: const Icon(Icons.history),
            onPressed: () => context.push(RoutePaths.stockMovements),
          ),
          IconButton(
            tooltip: 'Daftar Supplier',
            icon: const Icon(Icons.local_shipping_outlined),
            onPressed: () => context.push(RoutePaths.suppliers),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showIngredientForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Bahan'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: AppTextField(
              controller: _searchController,
              label: 'Cari bahan baku',
              hintText: 'Ketik nama bahan...',
              prefixIcon: const Icon(Icons.search),
              onChanged: (val) => ref
                  .read(ingredientSearchQueryProvider.notifier)
                  .setQuery(val),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: <Widget>[
                FilterChip(
                  label: const Text('Stok Menipis / Habis'),
                  selected: lowStockOnly,
                  onSelected: (_) =>
                      ref.read(lowStockFilterProvider.notifier).toggle(),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => context.push(RoutePaths.purchaseForm),
                  icon: const Icon(Icons.add_shopping_cart, size: 18),
                  label: const Text('Beli Bahan'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: ingredientsAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(ingredientsProvider),
              ),
              data: (ingredients) {
                if (ingredients.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.kitchen_outlined,
                    title: 'Belum Ada Bahan Baku',
                    subtitle: 'Tambahkan bahan baku seperti daging, mie, teh, atau gula untuk mengelola resep dan HPP otomatis.',
                    actionLabel: 'Tambah Bahan',
                    onAction: () => _showIngredientForm(),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: ingredients.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final ing = ingredients[index];
                    final statusLabel = ing.isOutOfStock
                        ? 'Habis'
                        : ing.isLowStock
                        ? 'Menipis'
                        : 'Aman';
                    final statusTone = ing.isOutOfStock
                        ? AppStatusTone.error
                        : ing.isLowStock
                        ? AppStatusTone.warning
                        : AppStatusTone.success;

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    ing.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall,
                                  ),
                                ),
                                AppStatusIndicator(
                                  label: statusLabel,
                                  tone: statusTone,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Stok: ${ing.formattedStock} • Rata-rata: ${CurrencyFormatter.format(ing.avgCostPerBaseUnitRp)}/${ing.baseUnit}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: () => _showAdjustStockSheet(ing),
                                  icon: const Icon(Icons.tune, size: 16),
                                  label: const Text('Sesuaikan Stok'),
                                ),
                                TextButton.icon(
                                  onPressed: () =>
                                      _showIngredientForm(existing: ing),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Edit'),
                                ),
                                TextButton.icon(
                                  onPressed: () async {
                                    final ok = await showAppConfirmationDialog(
                                      context,
                                      title: 'Hapus Bahan Baku?',
                                      message: 'Jika sudah memiliki riwayat atau dipakai di resep, bahan baku akan dinonaktifkan.',
                                      confirmLabel: 'Lanjutkan',
                                      isDestructive: true,
                                    );
                                    if (!ok || !context.mounted) return;
                                    final deleted = await ref
                                        .read(inventoryRepositoryProvider)
                                        .deleteOrDeactivateIngredient(ing.id);
                                    invalidateInventoryProviders(ref);
                                    if (context.mounted) {
                                      AppSnackbar.showSuccess(
                                        context,
                                        deleted
                                            ? 'Bahan baku dihapus.'
                                            : 'Bahan baku dinonaktifkan.',
                                      );
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                  ),
                                  label: const Text('Hapus'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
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
