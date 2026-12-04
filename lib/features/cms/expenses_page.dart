import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/finance_repository.dart';
import '../auth/auth_controller.dart';

final _allExpensesProvider = StreamProvider<List<Expense>>((ref) {
  return ref.watch(financeRepositoryProvider).watchExpenses();
});

final _expenseSummaryProvider = StreamProvider<ExpenseSummary>((ref) {
  return ref.watch(financeRepositoryProvider).watchExpenseSummary();
});

class ExpensesPage extends ConsumerStatefulWidget {
  const ExpensesPage({super.key});

  @override
  ConsumerState<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends ConsumerState<ExpensesPage> {
  String? _filterCategory;

  Future<void> _openEditor({Expense? existing}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ExpenseEditorDialog(existing: existing),
    );
  }

  Future<void> _deleteExpense(Expense exp) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus Pengeluaran?',
      message:
          'Catatan "${exp.category}" sebesar ${formatRupiah(exp.amount)} akan dihapus permanen.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(financeRepositoryProvider).deleteExpense(exp.id);
  }

  @override
  Widget build(BuildContext context) {
    final expenses = ref.watch(_allExpensesProvider).value ?? const [];
    final summary = ref.watch(_expenseSummaryProvider).value ??
        const ExpenseSummary(
          todayTotal: 0,
          monthTotal: 0,
          todayCount: 0,
          monthCount: 0,
        );

    final filtered = _filterCategory == null
        ? expenses
        : expenses.where((e) => e.category == _filterCategory).toList();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pengeluaran Operasional', style: AppTextStyles.h1),
                  Text(
                    'Catat biaya bahan baku, packaging, dan operasional harian kafe.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              TouchButton(
                label: 'Catat Pengeluaran',
                icon: FontAwesomeIcons.plus,
                variant: TouchButtonVariant.accent,
                onPressed: () => _openEditor(),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // 2 KPI Summary Cards
          LayoutBuilder(
            builder: (context, constraints) {
              final isStacked = constraints.maxWidth < 560;
              final todayCard = _ExpenseKpiCard(
                label: 'Pengeluaran Hari Ini',
                amount: summary.todayTotal,
                subtitle: '${summary.todayCount} catatan hari ini',
              );
              final monthCard = _ExpenseKpiCard(
                label: 'Pengeluaran Bulan Ini',
                amount: summary.monthTotal,
                subtitle: '${summary.monthCount} catatan bulan ini',
              );

              if (isStacked) {
                return Column(
                  children: [
                    todayCard,
                    const SizedBox(height: 10),
                    monthCard,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: todayCard),
                  const SizedBox(width: 14),
                  Expanded(child: monthCard),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          // Category filter pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CatFilterPill(
                label: 'Semua (${expenses.length})',
                selected: _filterCategory == null,
                onTap: () => setState(() => _filterCategory = null),
              ),
              for (final cat in kExpenseCategories)
                _CatFilterPill(
                  label: cat,
                  selected: _filterCategory == cat,
                  onTap: () => setState(() => _filterCategory = cat),
                ),
            ],
          ),

          const SizedBox(height: 14),

          // Expenses Table
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Belum ada catatan pengeluaran.',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: constraints.maxWidth,
                              ),
                              child: DataTable(
                                columnSpacing: 28,
                                horizontalMargin: 20,
                            headingRowColor: const WidgetStatePropertyAll(
                              AppColors.surfaceHover,
                            ),
                            dataRowMinHeight: 54,
                            dataRowMaxHeight: 64,
                            columns: const [
                              DataColumn(label: Text('Tanggal')),
                              DataColumn(label: Text('Kategori Biaya')),
                              DataColumn(label: Text('Catatan')),
                              DataColumn(
                                label: Text('Nominal'),
                                numeric: true,
                              ),
                              DataColumn(label: Text('Aksi')),
                            ],
                            rows: [
                              for (final exp in filtered)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        _formatIsoLabel(exp.expenseDate),
                                        style: AppTextStyles.numericBody,
                                      ),
                                    ),
                                    DataCell(
                                      StatusPill(
                                        label: exp.category,
                                        tone: StatusTone.neutral,
                                      ),
                                    ),
                                    DataCell(
                                      SizedBox(
                                        width: 240,
                                        child: Text(
                                          exp.note.isEmpty ? '—' : exp.note,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.body,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatRupiah(exp.amount),
                                        style: AppTextStyles.priceSmall.copyWith(
                                          color: AppColors.danger,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TouchButton(
                                            label: 'Edit',
                                            icon: FontAwesomeIcons.pen,
                                            variant: TouchButtonVariant.outline,
                                            minHeight: 38,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            onPressed: () =>
                                                _openEditor(existing: exp),
                                          ),
                                          const SizedBox(width: 6),
                                          IconButton(
                                            tooltip: 'Hapus',
                                            icon: const FaIcon(
                                              FontAwesomeIcons.trash,
                                              size: 14,
                                              color: AppColors.danger,
                                            ),
                                            onPressed: () =>
                                                _deleteExpense(exp),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatIsoLabel(String iso) {
    final dt = tryParseIsoDate(iso);
    return dt != null ? formatTanggalId(dt) : iso;
  }
}

class _ExpenseKpiCard extends StatelessWidget {
  const _ExpenseKpiCard({
    required this.label,
    required this.amount,
    required this.subtitle,
  });

  final String label;
  final int amount;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTextStyles.captionMedium),
          const SizedBox(height: 6),
          Text(
            formatRupiah(amount),
            style: AppTextStyles.priceLarge.copyWith(color: AppColors.danger),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

class _CatFilterPill extends StatelessWidget {
  const _CatFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.captionMedium.copyWith(
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpenseEditorDialog extends ConsumerStatefulWidget {
  const _ExpenseEditorDialog({this.existing});

  final Expense? existing;

  @override
  ConsumerState<_ExpenseEditorDialog> createState() =>
      _ExpenseEditorDialogState();
}

class _ExpenseEditorDialogState extends ConsumerState<_ExpenseEditorDialog> {
  late DateTime _selectedDate;
  late String _category;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _selectedDate =
        (e != null ? tryParseIsoDate(e.expenseDate) : null) ?? DateTime.now();
    _category = e != null && kExpenseCategories.contains(e.category)
        ? e.category
        : kExpenseCategories.first;
    _amountCtrl = TextEditingController(text: e != null ? '${e.amount}' : '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('id', 'ID'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final session = ref.read(authControllerProvider).session;
    if (session == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final repo = ref.read(financeRepositoryProvider);
      final amount = parseRupiahInput(_amountCtrl.text);
      final iso = toIsoDate(_selectedDate);

      if (widget.existing == null) {
        await repo.createExpense(
          userId: session.userId,
          expenseDate: iso,
          category: _category,
          amount: amount,
          note: _noteCtrl.text,
        );
      } else {
        await repo.updateExpense(
          id: widget.existing!.id,
          expenseDate: iso,
          category: _category,
          amount: amount,
          note: _noteCtrl.text,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null
                    ? 'Catat Pengeluaran'
                    : 'Edit Pengeluaran',
                style: AppTextStyles.h2,
              ),
              const SizedBox(height: 16),
              Text('Tanggal', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHover,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const FaIcon(
                        FontAwesomeIcons.calendar,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${formatTanggalId(_selectedDate)} (${toIsoDate(_selectedDate)})',
                        style: AppTextStyles.numericBody,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text('Kategori Biaya', style: AppTextStyles.captionMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in kExpenseCategories)
                    _CatFilterPill(
                      label: cat,
                      selected: _category == cat,
                      onTap: () => setState(() => _category = cat),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Nominal (Rp)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTextStyles.numericBody,
                decoration: const InputDecoration(hintText: '50000'),
              ),
              const SizedBox(height: 14),
              Text('Catatan (Opsional)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Beli susu UHT 6 liter & gelas cup',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Simpan',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.accent,
                    loading: _saving,
                    onPressed: _save,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
