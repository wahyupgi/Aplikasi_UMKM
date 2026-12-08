import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/constants/route_paths.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../../../inventory/presentation/providers/inventory_providers.dart';
import '../../domain/entities/product_form_input.dart';
import '../providers/product_providers.dart';

/// Formulir Tambah / Edit Produk.
class ProductFormPage extends ConsumerStatefulWidget {
  const ProductFormPage({super.key, this.productId});

  final String? productId;

  bool get isEdit => productId != null && productId!.isNotEmpty;

  @override
  ConsumerState<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends ConsumerState<ProductFormPage> {
  static const List<String> _unitOptions = <String>[
    'porsi',
    'gelas',
    'botol',
    'pcs',
    'bungkus',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _skuController = TextEditingController();
  final _sellingPriceController = TextEditingController();
  final _hppController = TextEditingController();
  final _unitController = TextEditingController(text: 'porsi');
  final _stockController = TextEditingController(text: '0');
  final _minStockController = TextEditingController(text: '0');
  final _descriptionController = TextEditingController();

  String? _selectedCategoryId;
  String? _imagePath;
  int _sellingPrice = 0;
  int _hppAmount = 0;
  String _hppMethod = AppConstants.hppMethodManual;
  String _stockMode = AppConstants.stockModeNone;
  bool _isActive = true;
  bool _isAvailable = true;
  bool _isLoadingInitial = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.isEdit) {
      _isLoadingInitial = true;
      Future<void>.microtask(_loadExisting);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _skuController.dispose();
    _sellingPriceController.dispose();
    _hppController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    _minStockController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    final product = await ref
        .read(productRepositoryProvider)
        .getProductById(widget.productId!);
    if (!mounted) return;
    if (product != null) {
      _nameController.text = product.name;
      _skuController.text = product.sku ?? '';
      _sellingPrice = product.sellingPrice;
      _sellingPriceController.text = product.sellingPrice > 0
          ? '${product.sellingPrice}'
          : '';
      _hppAmount = product.hppAmount;
      _hppController.text = product.hppAmount > 0 ? '${product.hppAmount}' : '';
      _unitController.text = product.unit;
      _descriptionController.text = product.description ?? '';
      _selectedCategoryId = product.categoryId;
      _imagePath = product.imagePath;
      _hppMethod = product.hppMethod;
      _stockMode = product.stockMode;
      _stockController.text = FixedPointMath.fromMilli(product.stockQtyMilli)
          .round()
          .toString();
      _minStockController.text = FixedPointMath.fromMilli(product.minStockMilli)
          .round()
          .toString();
      _isActive = product.isActive;
      _isAvailable = product.isAvailable;
    }
    setState(() => _isLoadingInitial = false);
  }

  Future<void> _pickPhoto() async {
    final path = await ref
        .read(localImageServiceProvider)
        .pickAndSaveImage(subfolder: 'products');
    if (path != null && mounted) {
      setState(() => _imagePath = path);
    }
  }

  Future<void> _quickAddCategory() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kategori Baru'),
        content: Form(
          key: formKey,
          child: AppTextField(
            controller: controller,
            label: 'Nama Kategori',
            validator: (v) =>
                Validators.requiredText(v, fieldName: 'Nama kategori'),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final created = await ref
          .read(categoryRepositoryProvider)
          .createCategory(name: controller.text);
      ref.invalidate(categoriesProvider);
      if (mounted) {
        setState(() => _selectedCategoryId = created.id);
      }
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    }
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;

    final stockQty = int.tryParse(_stockController.text.trim()) ?? 0;
    final minStockQty = int.tryParse(_minStockController.text.trim()) ?? 0;
    if (stockQty < 0 || minStockQty < 0) {
      AppSnackbar.showError(context, 'Jumlah stok tidak boleh negatif');
      return;
    }

    final input = ProductFormInput(
      name: _nameController.text,
      categoryId: _selectedCategoryId,
      sku: _skuController.text,
      imagePath: _imagePath,
      sellingPrice: _sellingPrice,
      hppAmount: _hppAmount,
      hppMethod: _hppMethod,
      unit: _unitController.text,
      description: _descriptionController.text,
      stockMode: _stockMode,
      stockQtyMilli: stockQty * FixedPointMath.scale,
      minStockMilli: minStockQty * FixedPointMath.scale,
      isActive: _isActive,
      isAvailable: _isAvailable,
    );

    setState(() => _isSaving = true);
    try {
      final repo = ref.read(productRepositoryProvider);
      if (widget.isEdit) {
        await repo.updateProduct(widget.productId!, input);
      } else {
        await repo.createProduct(input);
      }
      ref.invalidate(productsProvider);
      ref.invalidate(cashierProductsProvider);
      ref.invalidate(categoriesProvider);
      ref.invalidate(lowStockAlertCountProvider);
      if (!mounted) return;
      AppSnackbar.showSuccess(
        context,
        widget.isEdit ? 'Produk diperbarui.' : 'Produk ditambahkan.',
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
    final categoriesAsync = ref.watch(categoriesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Edit Produk' : 'Tambah Produk'),
      ),
      body: _isLoadingInitial
          ? const AppLoadingState()
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: <Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: <Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 64,
                              height: 64,
                              color: theme.colorScheme.surfaceContainerHighest,
                              child: _imagePath != null
                                  ? Image.file(
                                      File(_imagePath!),
                                      fit: BoxFit.cover,
                                    )
                                  : Icon(
                                      Icons.fastfood_outlined,
                                      color: theme.colorScheme.primary,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                AppSecondaryButton(
                                  label: _imagePath == null
                                      ? 'Pilih Foto'
                                      : 'Ganti Foto',
                                  icon: Icons.photo_camera_outlined,
                                  fullWidth: false,
                                  onPressed: _pickPhoto,
                                ),
                                if (_imagePath != null)
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => _imagePath = null),
                                    child: const Text('Hapus Foto'),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          AppTextField(
                            controller: _nameController,
                            label: 'Nama Produk *',
                            hintText: 'Contoh: Bakso Jumbo',
                            validator: (v) => Validators.requiredText(
                              v,
                              fieldName: 'Nama produk',
                            ),
                          ),
                          const SizedBox(height: 12),
                          categoriesAsync.when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, _) => const SizedBox.shrink(),
                            data: (categories) => Row(
                              children: <Widget>[
                                Expanded(
                                  child: DropdownButtonFormField<String?>(
                                    initialValue:
                                        categories.any(
                                          (c) => c.id == _selectedCategoryId,
                                        )
                                        ? _selectedCategoryId
                                        : null,
                                    decoration: const InputDecoration(
                                      labelText: 'Kategori',
                                    ),
                                    items: <DropdownMenuItem<String?>>[
                                      const DropdownMenuItem<String?>(
                                        value: null,
                                        child: Text('Tanpa Kategori'),
                                      ),
                                      ...categories.map(
                                        (cat) => DropdownMenuItem<String?>(
                                          value: cat.id,
                                          child: Text(cat.name),
                                        ),
                                      ),
                                    ],
                                    onChanged: (value) => setState(
                                      () => _selectedCategoryId = value,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.outlined(
                                  tooltip: 'Tambah Kategori Baru',
                                  onPressed: _quickAddCategory,
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          AppCurrencyField(
                            controller: _sellingPriceController,
                            label: 'Harga Jual *',
                            initialAmount: _sellingPrice,
                            validator: (v) => Validators.nonNegativeCurrency(
                              v,
                              fieldName: 'Harga jual',
                            ),
                            onAmountChanged: (val) => _sellingPrice = val,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Metode HPP (Harga Pokok)',
                            style: theme.textTheme.labelLarge,
                          ),
                          const SizedBox(height: 8),
                          SegmentedButton<String>(
                            segments: const <ButtonSegment<String>>[
                              ButtonSegment<String>(
                                value: AppConstants.hppMethodManual,
                                label: Text('Manual'),
                              ),
                              ButtonSegment<String>(
                                value: AppConstants.hppMethodRecipe,
                                label: Text('Resep Bahan'),
                              ),
                            ],
                            selected: <String>{_hppMethod},
                            onSelectionChanged: (sel) =>
                                setState(() => _hppMethod = sel.first),
                          ),
                          const SizedBox(height: 12),
                          if (_hppMethod == AppConstants.hppMethodManual)
                            AppCurrencyField(
                              controller: _hppController,
                              label: 'HPP per Produk',
                              initialAmount: _hppAmount,
                              helperText: 'Biaya modal per satuan untuk menghitung laba kotor.',
                              onAmountChanged: (val) => _hppAmount = val,
                            )
                          else if (widget.isEdit)
                            AppSecondaryButton(
                              label: 'Atur Resep & HPP Otomatis',
                              icon: Icons.receipt_outlined,
                              onPressed: () => context.push(
                                RoutePaths.productRecipePath(widget.productId!),
                              ),
                            )
                          else
                            const AppStatusIndicator(
                              label: 'Simpan produk terlebih dahulu untuk mengatur resep bahan baku.',
                              tone: AppStatusTone.info,
                            ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _unitController,
                            label: 'Satuan Jual *',
                            hintText: 'Contoh: porsi, gelas, pcs',
                            validator: (v) => Validators.requiredText(
                              v,
                              fieldName: 'Satuan jual',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            children: _unitOptions.map((u) {
                              return ActionChip(
                                label: Text(u),
                                onPressed: () =>
                                    setState(() => _unitController.text = u),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            controller: _descriptionController,
                            label: 'Deskripsi (Opsional)',
                            maxLines: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Pengelolaan Stok',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _stockMode,
                            decoration: const InputDecoration(
                              labelText: 'Mode Stok',
                            ),
                            items: const <DropdownMenuItem<String>>[
                              DropdownMenuItem<String>(
                                value: AppConstants.stockModeNone,
                                child: Text('Tanpa Pengelolaan Stok'),
                              ),
                              DropdownMenuItem<String>(
                                value: AppConstants.stockModeDirect,
                                child: Text('Stok Produk Jadi'),
                              ),
                              DropdownMenuItem<String>(
                                value: AppConstants.stockModeRecipe,
                                child: Text('Stok Bahan Baku (Resep)'),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _stockMode = value);
                              }
                            },
                          ),
                          if (_stockMode ==
                              AppConstants.stockModeDirect) ...<Widget>[
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: AppTextField(
                                    controller: _stockController,
                                    label: 'Stok Saat Ini',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: AppTextField(
                                    controller: _minStockController,
                                    label: 'Batas Minimum',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: <TextInputFormatter>[
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Tersedia di Kasir'),
                            value: _isAvailable,
                            onChanged: (v) => setState(() => _isAvailable = v),
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Produk Aktif'),
                            value: _isActive,
                            onChanged: (v) => setState(() => _isActive = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppPrimaryButton(
                    label: widget.isEdit ? 'Simpan Perubahan' : 'Simpan Produk',
                    icon: Icons.save_outlined,
                    isLoading: _isSaving,
                    onPressed: _save,
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}
