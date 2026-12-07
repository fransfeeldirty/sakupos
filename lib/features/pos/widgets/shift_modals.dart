import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/db/app_database.dart';
import '../../../data/repositories/shift_repository.dart';
import '../../auth/auth_controller.dart';

/// Opens the Opening Shift modal so the cashier can record initial drawer cash.
/// Returns the created [CashierShift] if opened, or `null` if cancelled.
Future<CashierShift?> showOpenShiftModal(BuildContext context) {
  return showDialog<CashierShift>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _OpenShiftDialog(),
  );
}

/// Opens the Blind Closing modal for [activeShift].
/// Stage 1 hides expected cash so cashier enters actual counted cash honestly;
/// Stage 2 displays the full Z-Report with cash difference.
Future<CashierShift?> showCloseShiftModal(
  BuildContext context,
  CashierShift activeShift,
) {
  return showDialog<CashierShift>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CloseShiftDialog(activeShift: activeShift),
  );
}

/// Read-only Z-Report detail dialog for CMS Shift History rows.
Future<void> showShiftSummaryDialog(
  BuildContext context,
  CashierShift shift,
) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _ShiftSummaryBody(
            shift: shift,
            onClose: () => Navigator.of(dialogContext).pop(),
          ),
        ),
      ),
    ),
  );
}

class _OpenShiftDialog extends ConsumerStatefulWidget {
  const _OpenShiftDialog();

  @override
  ConsumerState<_OpenShiftDialog> createState() => _OpenShiftDialogState();
}

class _OpenShiftDialogState extends ConsumerState<_OpenShiftDialog> {
  final _cashCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _cashCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int get _openingCash => int.tryParse(_cashCtrl.text.trim()) ?? 0;

  void _setQuickCash(int amount) {
    setState(() {
      _error = null;
      _cashCtrl.text = amount.toString();
      _cashCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _cashCtrl.text.length),
      );
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final session = ref.read(authControllerProvider).session;
    if (session == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final shift = await ref.read(shiftRepositoryProvider).openShift(
            userId: session.userId,
            userName: session.name,
            openingCash: _openingCash,
            note: _noteCtrl.text,
          );
      if (mounted) {
        Navigator.of(context).pop<CashierShift>(shift);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).session;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.brandAccentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.cashRegister,
                      size: 16,
                      color: AppColors.brandAccent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Buka Shift Kasir (Opening)', style: AppTextStyles.h2),
                        Text(
                          'Kasir: ${session?.name ?? '-'} • Catat modal awal di laci kas',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed:
                        _submitting ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              Text('Modal Awal Laci (Rp)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _cashCtrl,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _submit(),
                style: AppTextStyles.h2.copyWith(
                  fontFeatures: AppTextStyles.tabular,
                ),
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '0',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Terbaca: ${formatRupiah(_openingCash)}',
                style: AppTextStyles.numericCaption,
              ),
              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in const [0, 100000, 200000, 500000])
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _setQuickCash(preset),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _openingCash == preset
                              ? AppColors.brandAccentSoft
                              : AppColors.surfaceHover,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _openingCash == preset
                                ? AppColors.brandAccent
                                : AppColors.border,
                          ),
                        ),
                        child: Text(
                          formatRupiah(preset),
                          style: AppTextStyles.captionMedium.copyWith(
                            color: _openingCash == preset
                                ? AppColors.brandAccent
                                : AppColors.textPrimary,
                            fontFeatures: AppTextStyles.tabular,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 14),
              Text('Catatan Opening (Opsional)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _noteCtrl,
                maxLength: 160,
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: 'Contoh: Shift pagi, uang pecahan lengkap',
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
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
                    onPressed:
                        _submitting ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Buka Shift',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.accent,
                    loading: _submitting,
                    onPressed: _submit,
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

class _CloseShiftDialog extends ConsumerStatefulWidget {
  const _CloseShiftDialog({required this.activeShift});

  final CashierShift activeShift;

  @override
  ConsumerState<_CloseShiftDialog> createState() => _CloseShiftDialogState();
}

class _CloseShiftDialogState extends ConsumerState<_CloseShiftDialog> {
  final _actualCashCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;
  CashierShift? _closedShift;

  @override
  void dispose() {
    _actualCashCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  int? get _parsedActualCash {
    final raw = _actualCashCtrl.text.trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw);
  }

  Future<void> _submitClose() async {
    if (_submitting) return;
    final actual = _parsedActualCash;
    if (actual == null || actual < 0) {
      setState(
        () => _error = 'Masukkan total uang fisik aktual di laci kasir.',
      );
      return;
    }

    final session = ref.read(authControllerProvider).session;
    if (session == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final closed = await ref.read(shiftRepositoryProvider).closeShift(
            shiftId: widget.activeShift.id,
            closedByUserId: session.userId,
            closedByName: session.name,
            actualCash: actual,
            note: _noteCtrl.text,
          );
      if (mounted) {
        setState(() {
          _submitting = false;
          _closedShift = closed;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final closed = _closedShift;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: closed != null
              ? _ShiftSummaryBody(
                  shift: closed,
                  onClose: () => Navigator.of(context).pop<CashierShift>(closed),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const FaIcon(
                            FontAwesomeIcons.lock,
                            size: 16,
                            color: AppColors.warning,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tutup Shift Kasir (Blind Closing)',
                                style: AppTextStyles.h2,
                              ),
                              Text(
                                'Dibuka oleh ${widget.activeShift.openedByName} • ${formatTanggalWaktuId(widget.activeShift.openedAt)}',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const FaIcon(
                            FontAwesomeIcons.xmark,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: _submitting
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHover,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const FaIcon(
                            FontAwesomeIcons.circleInfo,
                            size: 14,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Mode Blind Closing: hitung seluruh uang tunai fisik di laci (termasuk modal awal), lalu masukkan nominalnya. Rekap & selisih kas akan tampil setelah konfirmasi.',
                              style: AppTextStyles.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      'Total Uang Fisik di Laci (Rp)',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _actualCashCtrl,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => setState(() => _error = null),
                      onSubmitted: (_) => _submitClose(),
                      style: AppTextStyles.h2.copyWith(
                        fontFeatures: AppTextStyles.tabular,
                      ),
                      decoration: const InputDecoration(
                        prefixText: 'Rp ',
                        hintText: 'Masukkan hasil hitung uang fisik...',
                      ),
                    ),
                    if (_parsedActualCash != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Terbaca: ${formatRupiah(_parsedActualCash!)}',
                        style: AppTextStyles.numericCaption,
                      ),
                    ],
                    const SizedBox(height: 14),

                    Text(
                      'Catatan Closing (Opsional)',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _noteCtrl,
                      maxLength: 200,
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: 'Contoh: Uang aman / keterangan jika ada selisih',
                      ),
                    ),

                    if (_error != null) ...[
                      const SizedBox(height: 10),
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
                          onPressed: _submitting
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                        TouchButton(
                          label: 'Konfirmasi & Tutup Shift',
                          icon: FontAwesomeIcons.check,
                          variant: TouchButtonVariant.primary,
                          loading: _submitting,
                          onPressed: _submitClose,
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

class _ShiftSummaryBody extends StatelessWidget {
  const _ShiftSummaryBody({
    required this.shift,
    required this.onClose,
  });

  final CashierShift shift;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final isClosed = shift.status == 'closed';
    final diff = shift.cashDifference ?? 0;
    final StatusTone diffTone = !isClosed
        ? StatusTone.accent
        : diff == 0
            ? StatusTone.success
            : diff > 0
                ? StatusTone.info
                : StatusTone.danger;
    final String diffLabel = !isClosed
        ? 'Shift Sedang Aktif'
        : diff == 0
            ? 'KAS PAS (Selisih Rp 0)'
            : diff > 0
                ? 'KAS LEBIH (+${formatRupiah(diff)})'
                : 'KAS KURANG (-${formatRupiah(diff.abs())})';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.successSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const FaIcon(
                FontAwesomeIcons.receipt,
                size: 16,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ringkasan Shift (Z-Report)', style: AppTextStyles.h2),
                  Text(
                    'Shift #${shift.id} • ${shift.openedByName}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        Align(
          alignment: Alignment.centerLeft,
          child: StatusPill(
            label: diffLabel,
            tone: diffTone,
            tabular: true,
          ),
        ),
        const SizedBox(height: 14),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceHover,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _SummaryRow(
                label: 'Waktu Buka',
                value:
                    '${formatTanggalWaktuId(shift.openedAt)} (${shift.openedByName})',
              ),
              if (shift.closedAt != null)
                _SummaryRow(
                  label: 'Waktu Tutup',
                  value:
                      '${formatTanggalWaktuId(shift.closedAt!)} (${shift.closedByName ?? '-'})',
                ),
              const Divider(height: 18),
              _SummaryRow(
                label: 'Modal Awal Laci',
                value: formatRupiah(shift.openingCash),
                numeric: true,
              ),
              _SummaryRow(
                label: 'Penjualan Tunai (Cash)',
                value: formatRupiah(shift.cashSales),
                numeric: true,
              ),
              _SummaryRow(
                label: 'Penjualan QRIS (Non-Tunai)',
                value: formatRupiah(shift.qrisSales),
                numeric: true,
              ),
              _SummaryRow(
                label: 'Total Transaksi Lunas',
                value: '${shift.transactionCount} nota',
                numeric: true,
              ),
              if (shift.voidCount > 0)
                _SummaryRow(
                  label: 'Nota Void',
                  value:
                      '${shift.voidCount} nota (${formatRupiah(shift.voidAmount)})',
                  numeric: true,
                  valueColor: AppColors.danger,
                ),
              if (isClosed) ...[
                const Divider(height: 18),
                _SummaryRow(
                  label: 'Kas Seharusnya (Modal + Cash)',
                  value: formatRupiah(shift.expectedCash),
                  numeric: true,
                  bold: true,
                ),
                _SummaryRow(
                  label: 'Kas Fisik Aktual',
                  value: formatRupiah(shift.actualCash ?? 0),
                  numeric: true,
                  bold: true,
                ),
                _SummaryRow(
                  label: 'Selisih Kas',
                  value: diff == 0
                      ? 'Rp 0 (Pas)'
                      : diff > 0
                          ? '+${formatRupiah(diff)} (Lebih)'
                          : '-${formatRupiah(diff.abs())} (Kurang)',
                  numeric: true,
                  bold: true,
                  valueColor: diff == 0
                      ? AppColors.success
                      : diff > 0
                          ? AppColors.info
                          : AppColors.danger,
                ),
              ],
            ],
          ),
        ),

        if (shift.openingNote.isNotEmpty || shift.closingNote.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (shift.openingNote.isNotEmpty)
                  Text(
                    'Catatan Opening: ${shift.openingNote}',
                    style: AppTextStyles.caption,
                  ),
                if (shift.closingNote.isNotEmpty) ...[
                  if (shift.openingNote.isNotEmpty) const SizedBox(height: 4),
                  Text(
                    'Catatan Closing: ${shift.closingNote}',
                    style: AppTextStyles.caption,
                  ),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TouchButton(
              label: 'Selesai',
              variant: TouchButtonVariant.primary,
              onPressed: onClose,
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.numeric = false,
    this.bold = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool numeric;
  final bool bold;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: bold ? AppTextStyles.bodySemiBold : AppTextStyles.caption,
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: (bold ? AppTextStyles.bodySemiBold : AppTextStyles.captionMedium)
                .copyWith(
              color: valueColor ?? AppColors.textPrimary,
              fontFeatures: numeric ? AppTextStyles.tabular : null,
            ),
          ),
        ],
      ),
    );
  }
}
