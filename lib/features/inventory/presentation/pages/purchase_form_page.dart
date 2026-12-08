import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/unit_constants.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

class _DraftPurchaseRow {
  _DraftPurchaseRow({required this.ingredient, required this.unit});

  IngredientEntity ingredient;
  String unit;
  final TextEditingController qtyController = TextEditingController();
  int totalCost = 0;

  void dispose() {
    qtyController.dispose();
  }
}

/// Halaman Pencatatan Pembelian Bahan Baku (mengupdate stok, WAC & HPP resep).
class PurchaseFormPage extends ConsumerStatefulWidget {
  const PurchaseFormPage({super.key});

  @override
  ConsumerState<PurchaseFormPage> createState() => _PurchaseFormPageState();
}

class _PurchaseFormPageState extends ConsumerState<PurchaseFormPage> {
  final _notesController = TextEditingController();
  final List<_DraftPurchaseRow> _rows = <_DraftPurchaseRow>[];
  String? _selectedSupplierId;
  DateTime _purchaseDate = DateTime.now();
  bool _isSaving = false;

  @override
  void dispose() {
    _notesController.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addRow(List<IngredientEntity> ingredients) {
    if (ingredients.isEmpty) return;
    final first = ingredients.first;
    setState(() {
      _rows.add(_DraftPurchaseRow(ingredient: first, unit: first.baseUnit));
    });
  }

  int get _grandTotal => _rows.fold(0, (sum, r) => sum + r.totalCost);

  Future<void> _submit() async {
    if (_isSaving) return;
    if (_rows.isEmpty) {
      AppSnackbar.showError(context, 'Tambahkan minimal 1 item pembelian.');
      return;
    }

    final inputs = <PurchaseItemInput>[];
    for (final row in _rows) {
      final qty = double.tryParse(
        row.qtyController.text.replaceAll(',', '.').trim(),
      );
      if (qty == null || qty <= 0) {
        AppSnackbar.showError(
          context,
          'Kuantitas beli untuk ${row.ingredient.name} harus lebih dari nol.',
        );
        return;
      }
      inputs.add(
        PurchaseItemInput(
          ingredientId: row.ingredient.id,
          inputQuantityMilli: FixedPointMath.toMilli(qty),
          inputUnit: row.unit,
          totalCost: row.totalCost,
        ),
      );
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .recordPurchase(
            supplierId: _selectedSupplierId,
            purchaseDate: _purchaseDate,
            items: inputs,
            notes: _notesController.text,
          );
      invalidateInventoryProviders(ref);
      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        'Pembelian disimpan, stok & WAC diperbarui.',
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
    final suppliersAsync = ref.watch(suppliersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pembelian Bahan Baku')),
      body: ingredientsAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(message: e.toString()),
        data: (ingredients) {
          if (ingredients.isEmpty) {
            return const AppEmptyState(
              icon: Icons.kitchen_outlined,
              title: 'Belum Ada Master Bahan Baku',
              subtitle: 'Tambahkan bahan baku terlebih dahulu di halaman Bahan Baku & Stok.',
            );
          }

          if (_rows.isEmpty) {
            _rows.add(
              _DraftPurchaseRow(
                ingredient: ingredients.first,
                unit: ingredients.first.baseUnit,
              ),
            );
          }

          final suppliers = suppliersAsync.value ?? const <SupplierEntity>[];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              const AppStatusIndicator(
                label: 'Pembelian dicatat sebagai arus kas keluar persediaan dan memperbarui biaya rata-rata (WAC) bahan baku.',
                tone: AppStatusTone.info,
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: <Widget>[
                      DropdownButtonFormField<String?>(
                        initialValue: _selectedSupplierId,
                        decoration: const InputDecoration(
                          labelText: 'Supplier (Opsional)',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tanpa Supplier'),
                          ),
                          ...suppliers.map(
                            (s) => DropdownMenuItem<String?>(
                              value: s.id,
                              child: Text(s.name),
                            ),
                          ),
                        ],
                        onChanged: (v) =>
                            setState(() => _selectedSupplierId = v),
                      ),
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: const Text('Tanggal Pembelian'),
                        subtitle: Text(
                          DateFormatter.formatFullDate(_purchaseDate),
                        ),
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _purchaseDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365),
                            ),
                          );
                          if (picked != null) {
                            setState(() => _purchaseDate = picked);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ...List<Widget>.generate(_rows.length, (idx) {
                final row = _rows[idx];
                final units = UnitConstants.compatibleUnitsFor(
                  row.ingredient.baseUnit,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: row.ingredient.id,
                                  decoration: const InputDecoration(
                                    labelText: 'Bahan Baku *',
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
                                    final nextIng = ingredients.firstWhere(
                                      (e) => e.id == id,
                                    );
                                    setState(() {
                                      row.ingredient = nextIng;
                                      row.unit = nextIng.baseUnit;
                                    });
                                  },
                                ),
                              ),
                              if (_rows.length > 1)
                                IconButton(
                                  tooltip: 'Hapus Item',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      row.dispose();
                                      _rows.removeAt(idx);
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
                                  controller: row.qtyController,
                                  label: 'Jumlah Beli *',
                                  hintText: 'Contoh: 1 atau 1.5',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: <TextInputFormatter>[
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[0-9.,]'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: row.unit,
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
                                      setState(() => row.unit = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          AppCurrencyField(
                            label: 'Total Harga Beli *',
                            onAmountChanged: (val) =>
                                setState(() => row.totalCost = val),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              AppSecondaryButton(
                label: 'Tambah Item Bahan',
                icon: Icons.add,
                onPressed: () => _addRow(ingredients),
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _notesController,
                label: 'Catatan Pembelian (Opsional)',
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Total Pembelian',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        CurrencyFormatter.format(_grandTotal),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              AppPrimaryButton(
                label: 'Simpan Pembelian',
                icon: Icons.save_outlined,
                isLoading: _isSaving,
                onPressed: _submit,
              ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }
}
