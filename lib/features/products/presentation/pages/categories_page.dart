import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/category_entity.dart';
import '../providers/product_providers.dart';

/// Halaman pengelolaan kategori produk (CRUD lengkap).
class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  Future<void> _showCategoryDialog(
    BuildContext context,
    WidgetRef ref, {
    CategoryEntity? existing,
  }) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(existing == null ? 'Tambah Kategori' : 'Edit Kategori'),
          content: Form(
            key: formKey,
            child: AppTextField(
              controller: controller,
              label: 'Nama Kategori',
              hintText: 'Contoh: Makanan, Minuman',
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
        );
      },
    );

    if (saved != true || !context.mounted) return;
    try {
      final repo = ref.read(categoryRepositoryProvider);
      if (existing == null) {
        await repo.createCategory(name: controller.text);
      } else {
        await repo.updateCategory(id: existing.id, name: controller.text);
      }
      ref.invalidate(categoriesProvider);
      ref.invalidate(productsProvider);
      if (context.mounted) {
        AppSnackbar.showSuccess(
          context,
          existing == null ? 'Kategori ditambahkan.' : 'Kategori diperbarui.',
        );
      }
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.showError(context, e.message);
    }
  }

  Future<void> _deleteCategory(
    BuildContext context,
    WidgetRef ref,
    CategoryEntity category,
  ) async {
    final confirmed = await showAppConfirmationDialog(
      context,
      title: 'Hapus Kategori?',
      message: 'Kategori "${category.name}" akan dihapus permanen.',
      confirmLabel: 'Hapus',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;

    try {
      await ref.read(categoryRepositoryProvider).deleteCategory(category.id);
      ref.invalidate(categoriesProvider);
      ref.invalidate(productsProvider);
      if (context.mounted) {
        AppSnackbar.showSuccess(context, 'Kategori dihapus.');
      }
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori Produk')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCategoryDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kategori'),
      ),
      body: categoriesAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(categoriesProvider),
        ),
        data: (categories) {
          if (categories.isEmpty) {
            return AppEmptyState(
              icon: Icons.category_outlined,
              title: 'Belum Ada Kategori',
              subtitle: 'Buat kategori untuk mengelompokkan menu di kasir agar mudah dicari.',
              actionLabel: 'Tambah Kategori',
              onAction: () => _showCategoryDialog(context, ref),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final category = categories[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.label_outline),
                  title: Text(category.name),
                  subtitle: Text('${category.productCount} produk'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _showCategoryDialog(
                          context,
                          ref,
                          existing: category,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hapus',
                        icon: Icon(
                          Icons.delete_outline,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: () =>
                            _deleteCategory(context, ref, category),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
