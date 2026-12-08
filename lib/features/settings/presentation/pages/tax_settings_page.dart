import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/fixed_point_math.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../../../cashier/presentation/providers/cashier_providers.dart';
import '../providers/settings_providers.dart';

/// Halaman pengaturan pajak transaksi yang dapat diaktifkan/dinonaktifkan
/// serta disesuaikan label dan persentasenya.
class TaxSettingsPage extends ConsumerStatefulWidget {
  const TaxSettingsPage({super.key});

  @override
  ConsumerState<TaxSettingsPage> createState() => _TaxSettingsPageState();
}

class _TaxSettingsPageState extends ConsumerState<TaxSettingsPage> {
  final _labelCtrl = TextEditingController();
  final _rateCtrl = TextEditingController();
  bool _initialized = false;
  bool _taxEnabled = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _labelCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  int get _parsedRateBps {
    final pct = double.tryParse(_rateCtrl.text.replaceAll(',', '.').trim());
    if (pct == null || pct < 0) return 0;
    return (pct * 100).round().clamp(0, 10000);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final label = _labelCtrl.text.trim();
    if (label.isEmpty) {
      AppSnackbar.showError(context, 'Label pajak wajib diisi.');
      return;
    }
    final pct = double.tryParse(_rateCtrl.text.replaceAll(',', '.').trim());
    if (pct == null || pct < 0 || pct > 100) {
      AppSnackbar.showError(context, 'Tarif pajak harus antara 0% - 100%.');
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref
          .read(settingsRepositoryProvider)
          .updateTaxSettings(
            enabled: _taxEnabled,
            label: label,
            rateBps: _parsedRateBps,
          );
      await ref.read(posConfigProvider.notifier).reload();
      ref.invalidate(appPreferencesProvider);
      if (!mounted) return;
      AppSnackbar.showSuccess(context, 'Pengaturan pajak disimpan.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefsAsync = ref.watch(appPreferencesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Pajak')),
      body: prefsAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(appPreferencesProvider),
        ),
        data: (prefs) {
          if (!_initialized) {
            _initialized = true;
            _taxEnabled = prefs.taxEnabled;
            _labelCtrl.text = prefs.taxLabel;
            final pct = prefs.taxRatePercent;
            _rateCtrl.text = pct == pct.roundToDouble()
                ? '${pct.round()}'
                : pct.toStringAsFixed(1);
          }

          const sampleSubtotal = 100000;
          final sampleTax = _taxEnabled
              ? FixedPointMath.calculatePercentageBps(
                  baseAmount: sampleSubtotal,
                  rateBps: _parsedRateBps,
                )
              : 0;
          final sampleGrandTotal = sampleSubtotal + sampleTax;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              const AppStatusIndicator(
                label: 'Tidak semua UMKM wajib memungut PPN. Pajak bersifat opsional dan dipisahkan dari omzet maupun laba bersih usaha.',
                tone: AppStatusTone.info,
              ),
              const SizedBox(height: 12),
              Card(
                child: SwitchListTile(
                  title: const Text('Aktifkan Pajak di Kasir'),
                  subtitle: Text(
                    _taxEnabled
                        ? 'Pajak otomatis dihitung saat checkout POS.'
                        : 'Transaksi berjalan tanpa tambahan pajak.',
                  ),
                  value: _taxEnabled,
                  onChanged: (v) => setState(() => _taxEnabled = v),
                ),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _labelCtrl,
                label: 'Label Pajak *',
                hintText: 'Contoh: Pajak, PPN, PB1, Pajak Resto',
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _rateCtrl,
                label: 'Tarif Pajak (%) *',
                hintText: 'Contoh: 10 atau 11',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Simulasi Perhitungan Struk',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const Text('Penjualan Bersih'),
                          Text(CurrencyFormatter.format(sampleSubtotal)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            _taxEnabled
                                ? '${_labelCtrl.text.trim().isEmpty ? 'Pajak' : _labelCtrl.text.trim()} (${_rateCtrl.text.isEmpty ? '0' : _rateCtrl.text}%)'
                                : 'Pajak (Nonaktif)',
                          ),
                          Text(CurrencyFormatter.format(sampleTax)),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'Grand Total',
                            style: theme.textTheme.titleSmall,
                          ),
                          Text(
                            CurrencyFormatter.format(sampleGrandTotal),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              AppPrimaryButton(
                label: 'Simpan Pengaturan Pajak',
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
