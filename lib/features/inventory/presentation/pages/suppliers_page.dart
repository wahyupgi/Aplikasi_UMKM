import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../domain/entities/inventory_entities.dart';
import '../providers/inventory_providers.dart';

/// Halaman CRUD Supplier Bahan Baku (opsional).
class SuppliersPage extends ConsumerWidget {
  const SuppliersPage({super.key});

  Future<void> _showDialog(
    BuildContext context,
    WidgetRef ref, {
    SupplierEntity? existing,
  }) async {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final phoneController = TextEditingController(text: existing?.phone ?? '');
    final addressController = TextEditingController(
      text: existing?.address ?? '',
    );
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'Tambah Supplier' : 'Edit Supplier'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppTextField(
                  controller: nameController,
                  label: 'Nama Supplier *',
                  validator: (v) =>
                      Validators.requiredText(v, fieldName: 'Nama supplier'),
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: phoneController,
                  label: 'Telepon (Opsional)',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                AppTextField(
                  controller: addressController,
                  label: 'Alamat (Opsional)',
                  maxLines: 2,
                ),
              ],
            ),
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
      final repo = ref.read(inventoryRepositoryProvider);
      if (existing == null) {
        await repo.createSupplier(
          name: nameController.text,
          phone: phoneController.text,
          address: addressController.text,
        );
      } else {
        await repo.updateSupplier(
          id: existing.id,
          name: nameController.text,
          phone: phoneController.text,
          address: addressController.text,
        );
      }
      invalidateInventoryProviders(ref);
      if (context.mounted) {
        AppSnackbar.showSuccess(
          context,
          existing == null ? 'Supplier ditambahkan.' : 'Supplier diperbarui.',
        );
      }
    } on AppException catch (e) {
      if (context.mounted) AppSnackbar.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suppliersAsync = ref.watch(suppliersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Supplier')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Supplier'),
      ),
      body: suppliersAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(message: e.toString()),
        data: (suppliers) {
          if (suppliers.isEmpty) {
            return AppEmptyState(
              icon: Icons.local_shipping_outlined,
              title: 'Belum Ada Supplier',
              subtitle: 'Catat pemasok bahan baku Anda (opsional).',
              actionLabel: 'Tambah Supplier',
              onAction: () => _showDialog(context, ref),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: suppliers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final s = suppliers[index];
              return Card(
                child: ListTile(
                  title: Text(s.name),
                  subtitle: Text(
                    <String?>[
                      s.phone,
                      s.address,
                    ].where((v) => v != null && v.isNotEmpty).join(' • '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _showDialog(context, ref, existing: s),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: () async {
                          final ok = await showAppConfirmationDialog(
                            context,
                            title: 'Hapus Supplier?',
                            message: 'Supplier "${s.name}" akan dihapus.',
                            confirmLabel: 'Hapus',
                            isDestructive: true,
                          );
                          if (!ok || !context.mounted) return;
                          await ref
                              .read(inventoryRepositoryProvider)
                              .deleteSupplier(s.id);
                          invalidateInventoryProviders(ref);
                        },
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
