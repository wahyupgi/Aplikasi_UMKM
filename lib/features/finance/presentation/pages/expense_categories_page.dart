import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/finance_entities.dart';
import '../providers/finance_providers.dart';

/// Halaman CRUD Kategori Pengeluaran (9 kategori bawaan + kustom pengguna).
class ExpenseCategoriesPage extends ConsumerWidget {
  const ExpenseCategoriesPage({super.key});

  Future<void> _showDialog(
    BuildContext context,
    WidgetRef ref, {
    ExpenseCategoryEntity? existing,
  }) async {
    final controller = TextEditingController(text: existing?.name ?? '');
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          existing == null ? 'Tambah Kategori Biaya' : 'Ubah Kategori Biaya',
        ),
        content: Form(
          key: formKey,
          child: AppTextField(
            controller: controller,
            label: 'Nama Kategori',
            hintText: 'Contoh: Internet / Promosi',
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
    if (confirmed != true || !context.mounted) return;

    try {
      final repo = ref.read(financeRepositoryProvider);
      if (existing == null) {
        await repo.createExpenseCategory(name: controller.text);
      } else {
        await repo.updateExpenseCategory(
          id: existing.id,
          name: controller.text,
        );
      }
      invalidateFinanceProviders(ref);
      if (context.mounted) {
        AppSnackbar.showSuccess(
          context,
          existing == null
              ? 'Kategori pengeluaran ditambahkan.'
              : 'Kategori pengeluaran diperbarui.',
        );
      }
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(expenseCategoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori Pengeluaran')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kategori'),
      ),
      body: categoriesAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(expenseCategoriesProvider),
        ),
        data: (categories) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          itemCount: categories.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final cat = categories[index];
            return Card(
              child: ListTile(
                title: Text(cat.name),
                subtitle: Text(
                  '${cat.expenseCount} catatan${cat.isDefault ? ' • Bawaan' : ''}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    IconButton(
                      tooltip: 'Ubah',
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _showDialog(context, ref, existing: cat),
                    ),
                    IconButton(
                      tooltip: 'Hapus',
                      icon: Icon(
                        Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () async {
                        final ok = await showAppConfirmationDialog(
                          context,
                          title: 'Hapus Kategori?',
                          message: 'Kategori "${cat.name}" akan dihapus.',
                          confirmLabel: 'Hapus',
                          isDestructive: true,
                        );
                        if (!ok || !context.mounted) return;
                        try {
                          await ref
                              .read(financeRepositoryProvider)
                              .deleteExpenseCategory(cat.id);
                          invalidateFinanceProviders(ref);
                          if (context.mounted) {
                            AppSnackbar.showSuccess(
                              context,
                              'Kategori dihapus.',
                            );
                          }
                        } on AppException catch (e) {
                          if (context.mounted) {
                            AppSnackbar.showError(context, e.message);
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
