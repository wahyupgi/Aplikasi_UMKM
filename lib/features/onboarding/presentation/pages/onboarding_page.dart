import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/providers/app_bootstrap_provider.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../products/presentation/providers/product_providers.dart';
import '../../domain/entities/business_profile.dart';
import '../providers/onboarding_providers.dart';

/// Halaman onboarding awal saat aplikasi pertama kali dibuka.
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  static const List<String> _presetBusinessTypes = <String>[
    'Bakso & Mie Ayam',
    'Warung Makan',
    'Kedai Kopi',
    'Jajanan & Minuman',
    'Toko Kelontong',
    'Lainnya',
  ];

  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _businessTypeController = TextEditingController(
    text: 'Bakso & Mie Ayam',
  );
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _taxLabelController = TextEditingController(
    text: AppConstants.defaultTaxLabel,
  );
  final _taxPercentController = TextEditingController(text: '10');
  final _pinController = TextEditingController();
  final _confirmPinController = TextEditingController();

  int _initialCapital = 0;
  String? _logoPath;
  bool _taxEnabled = true;
  bool _enablePin = false;
  bool _loadDemoData = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _businessNameController.dispose();
    _ownerNameController.dispose();
    _businessTypeController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _taxLabelController.dispose();
    _taxPercentController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final path = await ref
        .read(localImageServiceProvider)
        .pickAndSaveImage(subfolder: 'logos');
    if (path != null && mounted) {
      setState(() => _logoPath = path);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    if (_enablePin && _pinController.text != _confirmPinController.text) {
      AppSnackbar.showError(context, 'Konfirmasi PIN 6 digit tidak cocok');
      return;
    }

    final taxPercent = double.tryParse(
      _taxPercentController.text.replaceAll(',', '.').trim(),
    );
    if (_taxEnabled &&
        (taxPercent == null || taxPercent < 0 || taxPercent > 100)) {
      AppSnackbar.showError(context, 'Tarif pajak harus antara 0% - 100%');
      return;
    }
    final taxRateBps = _taxEnabled ? ((taxPercent ?? 0) * 100).round() : 0;

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(onboardingRepositoryProvider)
          .completeOnboarding(
            OnboardingSubmission(
              businessName: _businessNameController.text,
              ownerName: _ownerNameController.text,
              businessType: _businessTypeController.text,
              address: _addressController.text,
              phone: _phoneController.text,
              logoPath: _logoPath,
              initialCapital: _initialCapital,
              taxEnabled: _taxEnabled,
              taxLabel: _taxLabelController.text,
              taxRateBps: taxRateBps,
              enablePin: _enablePin,
              pin: _enablePin ? _pinController.text : null,
              loadDemoData: _loadDemoData,
            ),
          );

      ref.invalidate(businessProfileProvider);
      ref.invalidate(categoriesProvider);
      ref.invalidate(productsProvider);
      ref
          .read(appBootstrapProvider.notifier)
          .markOnboardingCompleted(pinEnabled: _enablePin);
    } on AppException catch (e) {
      if (mounted) AppSnackbar.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pinFormatters = <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(AppConstants.pinLength),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Siapkan Usaha Anda')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Text(
              'Selamat Datang di ${AppConstants.appName}',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              'Isi profil usaha singkat di bawah ini. Seluruh data tersimpan aman secara offline di perangkat Anda.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),

            // Bagian 1: Profil Usaha
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('1. Profil Usaha', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: theme.colorScheme.primary.withValues(
                            alpha: 0.12,
                          ),
                          backgroundImage: _logoPath != null
                              ? FileImage(File(_logoPath!))
                              : null,
                          child: _logoPath == null
                              ? Icon(
                                  Icons.storefront_outlined,
                                  color: theme.colorScheme.primary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: <Widget>[
                              AppSecondaryButton(
                                label: _logoPath == null
                                    ? 'Pilih Logo (Opsional)'
                                    : 'Ganti Logo',
                                icon: Icons.image_outlined,
                                fullWidth: false,
                                onPressed: _pickLogo,
                              ),
                              if (_logoPath != null)
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _logoPath = null),
                                  child: const Text('Hapus'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _businessNameController,
                      label: 'Nama Usaha *',
                      hintText: 'Contoh: Bakso Nusantara',
                      validator: (v) =>
                          Validators.requiredText(v, fieldName: 'Nama usaha'),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _ownerNameController,
                      label: 'Nama Pemilik *',
                      hintText: 'Contoh: Budi Santoso',
                      validator: (v) =>
                          Validators.requiredText(v, fieldName: 'Nama pemilik'),
                    ),
                    const SizedBox(height: 12),
                    Text('Jenis Usaha *', style: theme.textTheme.labelLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _presetBusinessTypes.map((type) {
                        final selected =
                            _businessTypeController.text.trim() == type;
                        return ChoiceChip(
                          label: Text(type),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              _businessTypeController.text = type == 'Lainnya'
                                  ? ''
                                  : type;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: _businessTypeController,
                      label: 'Keterangan Jenis Usaha *',
                      hintText: 'Contoh: Bakso & Mie Ayam',
                      validator: (v) =>
                          Validators.requiredText(v, fieldName: 'Jenis usaha'),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _addressController,
                      label: 'Alamat Usaha (Opsional)',
                      hintText: 'Contoh: Jl. Merdeka No. 10',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _phoneController,
                      label: 'Nomor Telepon (Opsional)',
                      hintText: 'Contoh: 081234567890',
                      keyboardType: TextInputType.phone,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Bagian 2: Modal Awal & Pajak
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '2. Modal Awal & Pajak',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    AppCurrencyField(
                      label: 'Modal Awal (Opsional)',
                      helperText: 'Dicatat sebagai modal & saldo kas awal, bukan pendapatan penjualan.',
                      onAmountChanged: (val) => _initialCapital = val,
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktifkan Pajak Transaksi'),
                      subtitle: const Text(
                        'Dapat diubah kapan saja melalui menu Profil.',
                      ),
                      value: _taxEnabled,
                      onChanged: (v) => setState(() => _taxEnabled = v),
                    ),
                    if (_taxEnabled) ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 2,
                            child: AppTextField(
                              controller: _taxLabelController,
                              label: 'Label Pajak',
                              hintText: 'Pajak',
                              validator: (v) => Validators.requiredText(
                                v,
                                fieldName: 'Label pajak',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppTextField(
                              controller: _taxPercentController,
                              label: 'Tarif (%)',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (v) => Validators.requiredText(
                                v,
                                fieldName: 'Tarif pajak',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Bagian 3: PIN Keamanan & Data Contoh
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '3. Keamanan & Data Contoh',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktifkan PIN Keamanan 6 Digit'),
                      subtitle: const Text(
                        'Melindungi aplikasi saat dibuka di perangkat.',
                      ),
                      value: _enablePin,
                      onChanged: (v) => setState(() => _enablePin = v),
                    ),
                    if (_enablePin) ...<Widget>[
                      const SizedBox(height: 8),
                      AppTextField(
                        controller: _pinController,
                        label: 'PIN 6 Digit *',
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: pinFormatters,
                        validator: (v) =>
                            _enablePin ? Validators.sixDigitPin(v) : null,
                      ),
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: _confirmPinController,
                        label: 'Konfirmasi PIN *',
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: pinFormatters,
                        validator: (v) =>
                            _enablePin ? Validators.sixDigitPin(v) : null,
                      ),
                    ],
                    const Divider(height: 24),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Muat Data Contoh Produk (Opsional)'),
                      subtitle: const Text(
                        'Menambahkan 6 menu contoh (Bakso Jumbo, Bakso Biasa, Mie Ayam, Es Teh, Es Jeruk, Air Mineral).',
                      ),
                      value: _loadDemoData,
                      onChanged: (v) => setState(() => _loadDemoData = v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            AppPrimaryButton(
              label: 'Mulai Gunakan UsahaFlow',
              icon: Icons.check_circle_outline,
              isLoading: _isSubmitting,
              onPressed: _submit,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
