import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../providers/finance_providers.dart';

/// Halaman Pencatatan & Riwayat Modal Usaha.
class CapitalManagementPage extends ConsumerWidget {
  const CapitalManagementPage({super.key});

  Future<void> _showCapitalForm(
    BuildContext context,
    WidgetRef ref, {
    required String movementType,
  }) async {
    var amount = 0;
    var selectedDate = DateTime.now();
    final notesController = TextEditingController();
    final isWithdrawal = movementType == 'WITHDRAWAL';
    var isSaving = false;

    await showAppBottomSheet<void>(
      context,
      title: isWithdrawal ? 'Tarik Modal Pemilik' : 'Tambah Modal Usaha',
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppCurrencyField(
                  label: 'Nominal *',
                  onAmountChanged: (val) => amount = val,
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('Tanggal Transaksi'),
                  subtitle: Text(DateFormatter.formatFullDate(selectedDate)),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) {
                      setSheetState(() => selectedDate = picked);
                    }
                  },
                ),
                const SizedBox(height: 8),
                AppTextField(
                  controller: notesController,
                  label: 'Catatan (Opsional)',
                  hintText: isWithdrawal
                      ? 'Contoh: Keperluan pribadi pemilik'
                      : 'Contoh: Tambahan modal beli gerobak',
                ),
                const SizedBox(height: 16),
                AppPrimaryButton(
                  label: isWithdrawal ? 'Simpan Penarikan' : 'Simpan Setoran',
                  isLoading: isSaving,
                  onPressed: () async {
                    if (isSaving) return;
                    if (amount <= 0) {
                      AppSnackbar.showError(
                        sheetContext,
                        'Nominal harus lebih dari Rp0',
                      );
                      return;
                    }
                    setSheetState(() => isSaving = true);
                    try {
                      await ref
                          .read(financeRepositoryProvider)
                          .recordCapitalMovement(
                            movementType: movementType,
                            amount: amount,
                            date: selectedDate,
                            notes: notesController.text,
                          );
                      invalidateFinanceProviders(ref);
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                        AppSnackbar.showSuccess(
                          context,
                          isWithdrawal
                              ? 'Penarikan modal dicatat.'
                              : 'Penambahan modal dicatat.',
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
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(capitalSummaryProvider);
    final movementsAsync = ref.watch(capitalMovementsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Modal Usaha')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          summaryAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: e.toString()),
            data: (summary) => Column(
              children: <Widget>[
                AppFinancialSummaryCard(
                  title: 'Total Modal Bersih',
                  amount: summary.netCapital,
                  icon: Icons.savings_outlined,
                  subtitle:
                      'Setoran ${CurrencyFormatter.format(summary.totalPaidIn)} • Penarikan ${CurrencyFormatter.format(summary.totalWithdrawals)}',
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AppPrimaryButton(
                        label: 'Tambah Modal',
                        icon: Icons.add,
                        onPressed: () => _showCapitalForm(
                          context,
                          ref,
                          movementType: 'DEPOSIT',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppSecondaryButton(
                        label: 'Tarik Modal',
                        icon: Icons.remove,
                        onPressed: () => _showCapitalForm(
                          context,
                          ref,
                          movementType: 'WITHDRAWAL',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const AppStatusIndicator(
            label: 'Setoran modal bukan omzet; penarikan pemilik bukan biaya operasional.',
            tone: AppStatusTone.info,
          ),
          const SizedBox(height: 16),
          Text(
            'Riwayat Perubahan Modal',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          movementsAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(message: e.toString()),
            data: (items) {
              if (items.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.savings_outlined,
                  title: 'Belum Ada Catatan Modal',
                  subtitle: 'Catat modal awal atau penambahan modal usaha Anda di sini.',
                );
              }
              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isOut = item.movementType == 'WITHDRAWAL';
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        isOut ? Icons.arrow_upward : Icons.arrow_downward,
                        color: isOut
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(item.displayTypeLabel),
                      subtitle: Text(
                        item.notes != null
                            ? '${item.movementDate} • ${item.notes}'
                            : item.movementDate,
                      ),
                      trailing: Text(
                        '${isOut ? '-' : '+'}${CurrencyFormatter.format(item.amount)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: isOut
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
