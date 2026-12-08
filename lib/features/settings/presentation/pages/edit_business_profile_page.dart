import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../onboarding/domain/entities/business_profile.dart';
import '../../../onboarding/presentation/providers/onboarding_providers.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../providers/settings_providers.dart';

/// Halaman edit profil usaha & logo usaha yang tersimpan lokal.
class EditBusinessProfilePage extends ConsumerStatefulWidget {
  const EditBusinessProfilePage({super.key});

  @override
  ConsumerState<EditBusinessProfilePage> createState() =>
      _EditBusinessProfilePageState();
}

class _EditBusinessProfilePageState
    extends ConsumerState<EditBusinessProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _businessTypeCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  bool _initialized = false;
  bool _isSaving = false;
  String? _logoPath;

  static const List<String> _businessTypeOptions = <String>[
    'Warung Bakso & Mie Ayam',
    'Warung Makan / Warteg',
    'Kedai Kopi / Minuman',
    'Toko Kelontong / Sembako',
    'Lainnya',
  ];

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _businessTypeCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _populate(BusinessProfile? profile) {
    if (_initialized) return;
    _initialized = true;
    if (profile != null) {
      _businessNameCtrl.text = profile.businessName;
      _ownerNameCtrl.text = profile.ownerName;
      _businessTypeCtrl.text = profile.businessType;
      _addressCtrl.text = profile.address ?? '';
      _phoneCtrl.text = profile.phone ?? '';
      _logoPath = profile.logoPath;
    }
  }

  Future<void> _pickLogo() async {
    try {
      final path = await ref
          .read(localImageServiceProvider)
          .pickAndSaveImage(subfolder: 'logo', source: ImageSource.gallery);
      if (path != null && mounted) {
        setState(() => _logoPath = path);
      }
    } catch (_) {
      if (mounted) {
        AppSnackbar.showError(context, 'Gagal memilih logo dari galeri.');
      }
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .updateBusinessProfile(
            businessName: _businessNameCtrl.text,
            ownerName: _ownerNameCtrl.text,
            businessType: _businessTypeCtrl.text,
            address: _addressCtrl.text,
            phone: _phoneCtrl.text,
            logoPath: _logoPath,
          );
      ref.invalidate(businessProfileProvider);
      if (!mounted) return;
      AppSnackbar.showSuccess(context, 'Profil usaha berhasil diperbarui.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(businessProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profil Usaha')),
      body: profileAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(businessProfileProvider),
        ),
        data: (profile) {
          _populate(profile);
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Center(
                  child: Column(
                    children: <Widget>[
                      CircleAvatar(
                        radius: 40,
                        backgroundColor: Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.12),
                        backgroundImage: _logoPath != null
                            ? FileImage(File(_logoPath!))
                            : null,
                        child: _logoPath == null
                            ? Icon(
                                Icons.storefront_outlined,
                                size: 36,
                                color: Theme.of(context).colorScheme.primary,
                              )
                            : null,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: <Widget>[
                          TextButton.icon(
                            onPressed: _pickLogo,
                            icon: const Icon(Icons.photo_library_outlined),
                            label: Text(
                              _logoPath == null ? 'Pilih Logo' : 'Ganti Logo',
                            ),
                          ),
                          if (_logoPath != null)
                            TextButton.icon(
                              onPressed: () => setState(() => _logoPath = null),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Hapus'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _businessNameCtrl,
                  label: 'Nama Usaha *',
                  hintText: 'Contoh: Bakso Mas Budi',
                  validator: (v) =>
                      Validators.requiredText(v, fieldName: 'Nama usaha'),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _ownerNameCtrl,
                  label: 'Nama Pemilik *',
                  hintText: 'Contoh: Budi Santoso',
                  validator: (v) =>
                      Validators.requiredText(v, fieldName: 'Nama pemilik'),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _businessTypeCtrl,
                  label: 'Jenis Usaha *',
                  hintText: 'Contoh: Warung Bakso & Mie Ayam',
                  validator: (v) =>
                      Validators.requiredText(v, fieldName: 'Jenis usaha'),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _businessTypeOptions.map((option) {
                    return ActionChip(
                      label: Text(option),
                      onPressed: () =>
                          setState(() => _businessTypeCtrl.text = option),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _addressCtrl,
                  label: 'Alamat Usaha (Opsional)',
                  hintText: 'Alamat lengkap untuk dicetak di struk',
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _phoneCtrl,
                  label: 'Nomor Telepon (Opsional)',
                  hintText: 'Contoh: 081234567890',
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 20),
                AppPrimaryButton(
                  label: 'Simpan Perubahan Profil',
                  icon: Icons.save_outlined,
                  isLoading: _isSaving,
                  onPressed: _save,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
