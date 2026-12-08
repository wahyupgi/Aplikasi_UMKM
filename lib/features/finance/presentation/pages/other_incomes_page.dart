import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../providers/finance_providers.dart';

/// Halaman Pencatatan Pendapatan Lain (non-penjualan kasir).
class OtherIncomesPage extends ConsumerWidget {
  const OtherIncomesPage({super.key});

  Future<void> _showAddIncomeSheet(BuildContext context, WidgetRef ref) async {
    final titleController = TextEditingController();
    final notesController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var amount = 0;
    var selectedDate = DateTime.now();
    var isSaving = false;

    await showAppBottomSheet<void>(
      context,
      title: 'Catat Pendapatan Lain',
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Form(
              key: formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  AppTextField(
                    controller: titleController,
                    label: 'Sumber Pendapatan *',
                    hintText: 'Contoh: Penjualan minyak jelantah / kardus',
                    validator: (v) => Validators.requiredText(
                      v,
                      fieldName: 'Sumber pendapatan',
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppCurrencyField(
                    label: 'Nominal *',
                    onAmountChanged: (val) => amount = val,
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_outlined),
                    title: const Text('Tanggal'),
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
                  AppTextField(
                    controller: notesController,
                    label: 'Catatan (Opsional)',
                  ),
                  const SizedBox(height: 16),
                  AppPrimaryButton(
                    label: 'Simpan Pendapatan',
                    isLoading: isSaving,
                    onPressed: () async {
                      if (isSaving || !formKey.currentState!.validate()) return;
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
                            .recordOtherIncome(
                              title: titleController.text,
                              amount: amount,
                              date: selectedDate,
                              notes: notesController.text,
                            );
                        invalidateFinanceProviders(ref);
                        if (sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                          AppSnackbar.showSuccess(
                            context,
                            'Pendapatan lain dicatat.',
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
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final incomesAsync = ref.watch(otherIncomesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pendapatan Lain')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddIncomeSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Catat Pendapatan'),
      ),
      body: incomesAsync.when(
        loading: () => const AppLoadingState(),
        error: (e, _) => AppErrorState(
          message: e.toString(),
          onRetry: () => ref.invalidate(otherIncomesProvider),
        ),
        data: (incomes) {
          if (incomes.isEmpty) {
            return AppEmptyState(
              icon: Icons.add_card_outlined,
              title: 'Belum Ada Pendapatan Lain',
              subtitle:
                  'Catat pemasukan tambahan di luar penjualan produk kasir.',
              actionLabel: 'Catat Pendapatan',
              onAction: () => _showAddIncomeSheet(context, ref),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: incomes.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = incomes[index];
              return Card(
                child: ListTile(
                  title: Text(item.title),
                  subtitle: Text(
                    item.notes != null
                        ? '${item.incomeDate} • ${item.notes}'
                        : item.incomeDate,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        CurrencyFormatter.format(item.amount),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final ok = await showAppConfirmationDialog(
                            context,
                            title: 'Hapus Pendapatan Lain?',
                            message: 'Catatan ini akan dihapus dan saldo kas disesuaikan.',
                            confirmLabel: 'Hapus',
                            isDestructive: true,
                          );
                          if (!ok || !context.mounted) return;
                          await ref
                              .read(financeRepositoryProvider)
                              .deleteOtherIncome(item.id);
                          invalidateFinanceProviders(ref);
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
