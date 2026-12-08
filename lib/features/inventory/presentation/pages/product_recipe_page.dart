import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/unit_constants.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../products/domain/entities/product_entity.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

class _DraftRecipeLine {
  _DraftRecipeLine({
    required this.ingredient,
    required this.unit,
    String initialQty = '',
  }) : qtyController = TextEditingController(text: initialQty);

  IngredientEntity ingredient;
  String unit;
  final TextEditingController qtyController;

  int get lineCostRp {
    final qty = double.tryParse(qtyController.text.replaceAll(',', '.').trim());
    if (qty == null || qty <= 0) return 0;
    final baseMilli = FixedPointMath.convertToBaseMilli(
      inputQuantityMilli: FixedPointMath.toMilli(qty),
      inputUnit: unit,
    );
    return FixedPointMath.calculateLineCostRp(
      quantityBaseMilli: baseMilli,
      unitCostMilli: ingredient.avgUnitCostMilli,
    );
  }

  void dispose() => qtyController.dispose();
}

/// Halaman Atur Resep Produk & Perhitungan HPP Otomatis.
class ProductRecipePage extends ConsumerStatefulWidget {
  const ProductRecipePage({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<ProductRecipePage> createState() => _ProductRecipePageState();
}

class _ProductRecipePageState extends ConsumerState<ProductRecipePage> {
  final List<_DraftRecipeLine> _lines = <_DraftRecipeLine>[];
  ProductEntity? _product;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _applyRecipeHpp = true;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final product = await ref
        .read(productRepositoryProvider)
        .getProductById(widget.productId);
    final ingredients = await ref.read(ingredientsProvider.future);
    final existingRecipe = await ref
        .read(inventoryRepositoryProvider)
        .getProductRecipe(widget.productId);

    if (!mounted) return;

    for (final line in _lines) {
      line.dispose();
    }
    _lines.clear();

    final byId = <String, IngredientEntity>{
      for (final ing in ingredients) ing.id: ing,
    };

    for (final item in existingRecipe) {
      final ing = byId[item.ingredientId];
      if (ing != null) {
        final val = FixedPointMath.fromMilli(item.inputQuantityMilli);
        final str = val == val.roundToDouble()
            ? val.round().toString()
            : val.toString();
        _lines.add(
          _DraftRecipeLine(
            ingredient: ing,
            unit: item.inputUnit,
            initialQty: str,
          ),
        );
      }
    }

    setState(() {
      _product = product;
      _isLoading = false;
    });
  }

  int get _totalRecipeHpp =>
      _lines.fold(0, (sum, line) => sum + line.lineCostRp);

  void _addLine(List<IngredientEntity> ingredients) {
    final usedIds = _lines.map((e) => e.ingredient.id).toSet();
    final available = ingredients
        .where((e) => !usedIds.contains(e.id))
        .toList();
    if (available.isEmpty) {
      AppSnackbar.showInfo(
        context,
        'Semua bahan baku sudah ditambahkan ke resep.',
      );
      return;
    }
    final first = available.first;
    setState(() {
      _lines.add(_DraftRecipeLine(ingredient: first, unit: first.baseUnit));
    });
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final inputs = <RecipeLineInput>[];
    for (final line in _lines) {
      final qty = double.tryParse(
        line.qtyController.text.replaceAll(',', '.').trim(),
      );
      if (qty == null || qty <= 0) {
        AppSnackbar.showError(
          context,
          'Takaran untuk ${line.ingredient.name} harus lebih dari nol.',
        );
        return;
      }
      inputs.add(
        RecipeLineInput(
          ingredientId: line.ingredient.id,
          inputQuantityMilli: FixedPointMath.toMilli(qty),
          inputUnit: line.unit,
        ),
      );
    }

    setState(() => _isSaving = true);
    try {
      final hpp = await ref
          .read(inventoryRepositoryProvider)
          .saveProductRecipe(
            productId: widget.productId,
            lines: inputs,
            setHppMethodToRecipe: _applyRecipeHpp,
          );
      ref.invalidate(productRecipeProvider(widget.productId));
      invalidateInventoryProviders(ref);
      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        'Resep disimpan. HPP Produk: ${CurrencyFormatter.format(hpp)}',
      );
      Navigator.of(context).pop();
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ingredientsAsync = ref.watch(ingredientsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Resep Produk & HPP Otomatis')),
      body: _isLoading
          ? const AppLoadingState()
          : _product == null
          ? const AppEmptyState(
              icon: Icons.fastfood_outlined,
              title: 'Produk Tidak Ditemukan',
              subtitle: 'Produk tidak tersedia.',
            )
          : ingredientsAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(message: e.toString()),
              data: (ingredients) {
                if (ingredients.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.kitchen_outlined,
                    title: 'Belum Ada Bahan Baku',
                    subtitle: 'Tambahkan bahan baku terlebih dahulu di menu Bahan Baku & Stok.',
                  );
                }

                final totalHpp = _totalRecipeHpp;
                final estGrossProfit = _product!.sellingPrice - totalHpp;

                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _product!.name,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                const Text('Harga Jual'),
                                Text(
                                  CurrencyFormatter.format(
                                    _product!.sellingPrice,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                const Text('Total HPP Resep'),
                                Text(
                                  CurrencyFormatter.format(totalHpp),
                                  style: Theme.of(context).textTheme.titleSmall
                                      ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                const Text('Estimasi Laba Kotor'),
                                Text(
                                  CurrencyFormatter.format(estGrossProfit),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...List<Widget>.generate(_lines.length, (idx) {
                      final line = _lines[idx];
                      final units = UnitConstants.compatibleUnitsFor(
                        line.ingredient.baseUnit,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        initialValue: line.ingredient.id,
                                        decoration: const InputDecoration(
                                          labelText: 'Bahan Baku',
                                        ),
                                        items: ingredients
                                            .map(
                                              (ing) => DropdownMenuItem<String>(
                                                value: ing.id,
                                                child: Text(ing.name),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (id) {
                                          if (id == null) return;
                                          final nextIng = ingredients
                                              .firstWhere((e) => e.id == id);
                                          setState(() {
                                            line.ingredient = nextIng;
                                            line.unit = nextIng.baseUnit;
                                          });
                                        },
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Hapus Bahan',
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          line.dispose();
                                          _lines.removeAt(idx);
                                        });
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      flex: 2,
                                      child: AppTextField(
                                        controller: line.qtyController,
                                        label: 'Takaran per ${_product!.unit}',
                                        hintText: 'Contoh: 100',
                                        keyboardType:
                                            const TextInputType.numberWithOptions(
                                              decimal: true,
                                            ),
                                        inputFormatters: <TextInputFormatter>[
                                          FilteringTextInputFormatter.allow(
                                            RegExp(r'[0-9.,]'),
                                          ),
                                        ],
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        initialValue: line.unit,
                                        decoration: const InputDecoration(
                                          labelText: 'Satuan',
                                        ),
                                        items: units
                                            .map(
                                              (u) => DropdownMenuItem<String>(
                                                value: u,
                                                child: Text(u),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (v) {
                                          if (v != null) {
                                            setState(() => line.unit = v);
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Estimasi biaya bahan: ${CurrencyFormatter.format(line.lineCostRp)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                    AppSecondaryButton(
                      label: 'Tambah Bahan ke Resep',
                      icon: Icons.add,
                      onPressed: () => _addLine(ingredients),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Gunakan HPP Otomatis dari Resep'),
                      subtitle: const Text(
                        'HPP produk otomatis diperbarui setiap kali harga rata-rata bahan baku berubah.',
                      ),
                      value: _applyRecipeHpp,
                      onChanged: (v) => setState(() => _applyRecipeHpp = v),
                    ),
                    const SizedBox(height: 12),
                    AppPrimaryButton(
                      label: 'Simpan Resep',
                      icon: Icons.save_outlined,
                      isLoading: _isSaving,
                      onPressed: _save,
                    ),
                  ],
                );
              },
            ),
    );
  }
}
