import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/route_paths.dart';
import '../../../../core/exceptions/app_exception.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../shared/widgets/shared_widgets.dart';
import '../providers/finance_providers.dart';

/// Halaman Pencatatan Pengeluaran Operasional & Beban Lain.
class ExpensesPage extends ConsumerWidget {
  const ExpensesPage({super.key});

  Future<void> _showAddExpenseSheet(BuildContext context, WidgetRef ref) async {
    final categories = await ref.read(expenseCategoriesProvider.future);
    if (!context.mounted) return;
    if (categories.isEmpty) {
      AppSnackbar.showError(context, 'Tambahkan kategori pengeluaran dahulu.');
      return;
    }

    var selectedCategoryId = categories.first.id;
    var expenseType = 'OPERATIONAL';
    var amount = 0;
    var selectedDate = DateTime.now();
    final notesController = TextEditingController();
    var isSaving = false;

    await showAppBottomSheet<void>(
      context,
      title: 'Catat Pengeluaran',
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<String>(
                  initialValue: selectedCategoryId,
                  decoration: const InputDecoration(labelText: 'Kategori *'),
                  items: categories
                      .map(
                        (cat) => DropdownMenuItem<String>(
                          value: cat.id,
                          child: Text(cat.name),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setSheetState(() => selectedCategoryId = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                AppCurrencyField(
                  label: 'Nominal Pengeluaran *',
                  onAmountChanged: (val) => amount = val,
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const <ButtonSegment<String>>[
                    ButtonSegment<String>(
                      value: 'OPERATIONAL',
                      label: Text('Biaya Operasional'),
                    ),
                    ButtonSegment<String>(
                      value: 'OTHER',
                      label: Text('Beban Lain'),
                    ),
                  ],
                  selected: <String>{expenseType},
                  onSelectionChanged: (sel) =>
                      setSheetState(() => expenseType = sel.first),
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('Tanggal Pengeluaran'),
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
                  hintText: 'Contoh: Beli tabung gas 3 kg',
                ),
                const SizedBox(height: 16),
                AppPrimaryButton(
                  label: 'Simpan Pengeluaran',
                  isLoading: isSaving,
                  onPressed: () async {
                    if (isSaving) return;
                    if (amount <= 0) {
                      AppSnackbar.showError(
                        sheetContext,
                        'Nominal pengeluaran harus lebih dari Rp0',
                      );
                      return;
                    }
                    setSheetState(() => isSaving = true);
                    try {
                      await ref
                          .read(financeRepositoryProvider)
                          .recordExpense(
                            expenseCategoryId: selectedCategoryId,
                            amount: amount,
                            date: selectedDate,
                            expenseType: expenseType,
                            notes: notesController.text,
                          );
                      invalidateFinanceProviders(ref);
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                        AppSnackbar.showSuccess(
                          context,
                          'Pengeluaran berhasil dicatat.',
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
    final categoriesAsync = ref.watch(expenseCategoriesProvider);
    final selectedCatId = ref.watch(expenseCategoryFilterProvider);
    final expensesAsync = ref.watch(expensesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengeluaran'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Kelola Kategori Pengeluaran',
            icon: const Icon(Icons.category_outlined),
            onPressed: () => context.push(RoutePaths.expenseCategories),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddExpenseSheet(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Catat Pengeluaran'),
      ),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: const AppStatusIndicator(
              label: 'Pembelian bahan baku dicatat di menu Bahan Baku agar tidak dihitung ganda dengan HPP.',
              tone: AppStatusTone.info,
            ),
          ),
          categoriesAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (categories) => SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: const Text('Semua'),
                      selected: selectedCatId == null,
                      onSelected: (_) => ref
                          .read(expenseCategoryFilterProvider.notifier)
                          .setCategory(null),
                    ),
                  ),
                  ...categories.map((cat) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(cat.name),
                        selected: selectedCatId == cat.id,
                        onSelected: (_) => ref
                            .read(expenseCategoryFilterProvider.notifier)
                            .setCategory(
                              selectedCatId == cat.id ? null : cat.id,
                            ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: expensesAsync.when(
              loading: () => const AppLoadingState(),
              error: (e, _) => AppErrorState(
                message: e.toString(),
                onRetry: () => ref.invalidate(expensesProvider),
              ),
              data: (expenses) {
                if (expenses.isEmpty) {
                  return AppEmptyState(
                    icon: Icons.money_off_outlined,
                    title: 'Belum Ada Pengeluaran',
                    subtitle: 'Catat pengeluaran seperti gas, listrik, kemasan, atau sewa.',
                    actionLabel: 'Catat Pengeluaran',
                    onAction: () => _showAddExpenseSheet(context, ref),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                  itemCount: expenses.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = expenses[index];
                    return Card(
                      child: ListTile(
                        title: Text(item.categoryName ?? 'Pengeluaran'),
                        subtitle: Text(
                          item.notes != null
                              ? '${item.expenseDate} • ${item.notes}'
                              : item.expenseDate,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              CurrencyFormatter.format(item.amount),
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                            ),
                            IconButton(
                              tooltip: 'Hapus',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                final ok = await showAppConfirmationDialog(
                                  context,
                                  title: 'Hapus Pengeluaran?',
                                  message: 'Catatan pengeluaran ini akan dihapus dan saldo kas disesuaikan.',
                                  confirmLabel: 'Hapus',
                                  isDestructive: true,
                                );
                                if (!ok || !context.mounted) return;
                                await ref
                                    .read(financeRepositoryProvider)
                                    .deleteExpense(item.id);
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
          ),
        ],
      ),
    );
  }
}
