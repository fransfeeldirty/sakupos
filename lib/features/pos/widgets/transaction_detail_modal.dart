import 'dart:async';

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
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/finance_repository.dart';
import '../../../data/repositories/pos_repository.dart';
import '../../auth/auth_controller.dart';
import 'bill_preview_modal.dart';

const List<String> kQuickVoidReasons = [
  'Salah input menu',
  'Pelanggan batal',
  'Salah metode bayar',
  'Salah nominal',
];

/// Opens the transaction receipt detail modal with audit info & Void Bill action.
/// Returns the updated voided [Transaction] if voided, or `null` otherwise.
Future<Transaction?> showTransactionDetailModal(
  BuildContext context,
  Transaction tx,
) {
  return showDialog<Transaction?>(
    context: context,
    builder: (_) => _TransactionDetailModal(initialTx: tx),
  );
}

class _TransactionDetailModal extends ConsumerStatefulWidget {
  const _TransactionDetailModal({required this.initialTx});

  final Transaction initialTx;

  @override
  ConsumerState<_TransactionDetailModal> createState() =>
      _TransactionDetailModalState();
}

class _TransactionDetailModalState
    extends ConsumerState<_TransactionDetailModal> {
  late Transaction _tx;
  late Future<List<TransactionItem>> _itemsFuture;

  @override
  void initState() {
    super.initState();
    _tx = widget.initialTx;
    _itemsFuture =
        ref.read(financeRepositoryProvider).getTransactionItems(_tx.id);
  }

  Future<void> _openVoidDialog() async {
    final voided = await showDialog<Transaction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _VoidBillDialog(tx: _tx),
    );
    if (voided != null && mounted) {
      setState(() => _tx = voided);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text('Nota ${voided.invoiceNo} berhasil dibatalkan (VOID).'),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isVoided = _tx.status == 'voided';

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _tx.invoiceNo,
                                style: AppTextStyles.h2,
                              ),
                            ),
                            if (isVoided) ...[
                              const SizedBox(width: 8),
                              const StatusPill(
                                label: 'VOID',
                                tone: StatusTone.danger,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatTanggalWaktuId(_tx.createdAt)} • Kasir: ${_tx.cashierName}',
                          style: AppTextStyles.numericCaption,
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
                    onPressed: () => Navigator.of(context).pop(
                      isVoided && widget.initialTx.status != 'voided'
                          ? _tx
                          : null,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  StatusPill(
                    label: _tx.orderType == 'online' ? 'Online' : 'Dine In',
                    tone: _tx.orderType == 'online'
                        ? StatusTone.online
                        : StatusTone.neutral,
                  ),
                  StatusPill(
                    label: _tx.paymentMethod == 'cash' ? 'Cash' : 'QRIS',
                    tone: _tx.paymentMethod == 'cash'
                        ? StatusTone.success
                        : StatusTone.info,
                  ),
                  StatusPill(
                    label: isVoided ? 'Dibatalkan (VOID)' : 'Lunas',
                    tone: isVoided ? StatusTone.danger : StatusTone.success,
                  ),
                ],
              ),

              if (isVoided) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nota Dibatalkan (VOID)',
                        style: AppTextStyles.captionMedium.copyWith(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Oleh: ${_tx.voidedByName ?? '-'}${_tx.voidedAt != null ? ' • ${formatTanggalWaktuId(_tx.voidedAt!)}' : ''}',
                        style: AppTextStyles.numericCaption.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                      if (_tx.voidReason.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Alasan: ${_tx.voidReason}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),
              const Divider(height: 1),
              const SizedBox(height: 12),

              FutureBuilder<List<TransactionItem>>(
                future: _itemsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final items = snapshot.data ?? const [];
                  return ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final item = items[idx];
                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.itemName,
                                    style: AppTextStyles.bodySemiBold,
                                  ),
                                  Text(
                                    '${formatRupiah(item.unitPrice)} × ${item.qty}',
                                    style: AppTextStyles.numericCaption,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatRupiah(item.lineTotal),
                              style: AppTextStyles.priceSmall.copyWith(
                                decoration: isVoided
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: isVoided
                                    ? AppColors.textMuted
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),

              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),

              _DetailRow('Subtotal', formatRupiah(_tx.subtotal)),
              if (_tx.discountAmount > 0)
                _DetailRow(
                  'Diskon',
                  '-${formatRupiah(_tx.discountAmount)}',
                  valueColor: AppColors.success,
                ),
              _DetailRow(
                'Total Bayar',
                formatRupiah(_tx.totalAmount),
                bold: true,
                strikethrough: isVoided,
                valueColor: isVoided ? AppColors.danger : null,
              ),
              if (_tx.paymentMethod == 'cash') ...[
                const SizedBox(height: 4),
                _DetailRow('Uang Diterima', formatRupiah(_tx.cashReceived)),
                _DetailRow('Kembalian', formatRupiah(_tx.changeAmount)),
              ],

              const SizedBox(height: 18),

              Row(
                children: [
                  if (!isVoided) ...[
                    Expanded(
                      child: TouchButton(
                        label: 'Void Nota',
                        icon: FontAwesomeIcons.xmark,
                        variant: TouchButtonVariant.danger,
                        expanded: true,
                        onPressed: _openVoidDialog,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: TouchButton(
                      label: 'Preview Bill',
                      icon: FontAwesomeIcons.receipt,
                      variant: TouchButtonVariant.primary,
                      expanded: true,
                      onPressed: () => showBillPreviewModal(
                        context,
                        transaction: _tx,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TouchButton(
                      label: 'Tutup',
                      variant: TouchButtonVariant.outline,
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(
                        isVoided && widget.initialTx.status != 'voided'
                            ? _tx
                            : null,
                      ),
                    ),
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

class _VoidBillDialog extends ConsumerStatefulWidget {
  const _VoidBillDialog({required this.tx});

  final Transaction tx;

  @override
  ConsumerState<_VoidBillDialog> createState() => _VoidBillDialogState();
}

class _VoidBillDialogState extends ConsumerState<_VoidBillDialog> {
  final _reasonCtrl = TextEditingController();
  final _adminPinCtrl = TextEditingController();
  bool _restoreStock = true;
  bool _submitting = false;
  String? _error;
  int _lockSeconds = 0;
  Timer? _lockTimer;

  @override
  void initState() {
    super.initState();
    Future.microtask(_syncPinLockout);
  }

  @override
  void dispose() {
    _lockTimer?.cancel();
    _reasonCtrl.dispose();
    _adminPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _syncPinLockout() async {
    final status =
        await ref.read(authRepositoryProvider).getPinLockoutStatus();
    if (!mounted) return;
    final rem = status.remainingSecondsAt(DateTime.now());
    if (rem > 0) {
      _startVoidLockoutTimer(rem);
    }
  }

  void _startVoidLockoutTimer(int seconds) {
    _lockTimer?.cancel();
    setState(() {
      _lockSeconds = seconds;
      _error =
          'Terlalu banyak percobaan PIN salah. Otorisasi dikunci $seconds detik.';
    });
    _lockTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_lockSeconds <= 1) {
        timer.cancel();
        setState(() {
          _lockSeconds = 0;
          _error = null;
        });
      } else {
        setState(() {
          _lockSeconds--;
          _error =
              'Terlalu banyak percobaan PIN salah. Otorisasi dikunci $_lockSeconds detik.';
        });
      }
    });
  }

  Future<void> _submitVoid() async {
    if (_submitting || _lockSeconds > 0) return;
    final session = ref.read(authControllerProvider).session;
    if (session == null) return;

    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Pilih atau tulis alasan pembatalan nota.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      var authorizerId = session.userId;
      var authorizerName = session.name;

      // Staff MUST authorize with an active System Admin's 6-digit PIN
      // protected by the centralized persistent brute-force lockout.
      if (!session.isAdmin) {
        final pin = _adminPinCtrl.text.trim();
        if (pin.length != 6) {
          setState(() {
            _submitting = false;
            _error = 'Masukkan 6 digit PIN System Admin untuk otorisasi void.';
          });
          return;
        }
        final verifyRes = await ref
            .read(authRepositoryProvider)
            .verifyPinWithLockout(pin, requireAdmin: true);
        if (verifyRes.user == null) {
          if (!mounted) return;
          _adminPinCtrl.clear();
          final rem = verifyRes.lockout.remainingSecondsAt(DateTime.now());
          if (rem > 0) {
            setState(() => _submitting = false);
            _startVoidLockoutTimer(rem);
            return;
          }
          final remainingTries =
              kMaxPinFailedAttempts - verifyRes.lockout.failedAttempts;
          setState(() {
            _submitting = false;
            _error =
                'PIN System Admin tidak valid atau bukan akun Admin (sisa $remainingTries percobaan).';
          });
          return;
        }
        authorizerId = verifyRes.user!.id;
        authorizerName = verifyRes.user!.name;
      }

      final voided = await ref.read(posRepositoryProvider).voidTransaction(
            transactionId: widget.tx.id,
            voidedByUserId: authorizerId,
            voidedByName: authorizerName,
            reason: reason,
            restoreStock: _restoreStock,
          );

      if (mounted) {
        Navigator.of(context).pop<Transaction>(voided);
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
    final isAdmin = ref.watch(authControllerProvider).session?.isAdmin ?? false;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.dangerSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.circleExclamation,
                      size: 16,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Konfirmasi Void Nota', style: AppTextStyles.h2),
                        Text(
                          '${widget.tx.invoiceNo} • ${formatRupiah(widget.tx.totalAmount)}',
                          style: AppTextStyles.numericCaption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text('Alasan Pembatalan (Wajib)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final preset in kQuickVoidReasons)
                    Material(
                      color: _reasonCtrl.text == preset
                          ? AppColors.dangerSoft
                          : AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        onTap: () => setState(() {
                          _reasonCtrl.text = preset;
                          _error = null;
                        }),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _reasonCtrl.text == preset
                                  ? AppColors.danger
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            preset,
                            style: AppTextStyles.captionMedium.copyWith(
                              color: _reasonCtrl.text == preset
                                  ? AppColors.danger
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _reasonCtrl,
                maxLines: 2,
                onChanged: (_) => setState(() => _error = null),
                decoration: const InputDecoration(
                  hintText: 'Tulis alasan pembatalan nota...',
                ),
              ),

              const SizedBox(height: 14),

              // Restore Stock Toggle
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceHover,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kembalikan Stok Menu',
                            style: AppTextStyles.bodySemiBold,
                          ),
                          Text(
                            'Matikan jika produk sudah terlanjur dibuat/rusak',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _restoreStock,
                      onChanged: (v) => setState(() => _restoreStock = v),
                    ),
                  ],
                ),
              ),

              // Admin PIN verification when Staff triggers Void
              if (!isAdmin) ...[
                const SizedBox(height: 14),
                Text(
                  'Otorisasi PIN System Admin (6 Digit)',
                  style: AppTextStyles.captionMedium.copyWith(
                    color: AppColors.brandPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _adminPinCtrl,
                  enabled: _lockSeconds == 0 && !_submitting,
                  obscureText: true,
                  maxLength: 6,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTextStyles.numericBody.copyWith(letterSpacing: 4),
                  decoration: const InputDecoration(
                    hintText: '••••••',
                    counterText: '',
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(left: 12, right: 8),
                      child: FaIcon(
                        FontAwesomeIcons.lock,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                    ),
                    prefixIconConstraints: BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
                ),
              ],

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
                    onPressed:
                        _submitting ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: _lockSeconds > 0
                        ? 'Terkunci (${_lockSeconds}d)'
                        : 'Ya, Void Nota',
                    icon: FontAwesomeIcons.xmark,
                    variant: TouchButtonVariant.danger,
                    loading: _submitting,
                    onPressed: _lockSeconds > 0 ? null : _submitVoid,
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

class _DetailRow extends StatelessWidget {
  const _DetailRow(
    this.label,
    this.value, {
    this.bold = false,
    this.strikethrough = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool bold;
  final bool strikethrough;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: bold ? AppTextStyles.bodySemiBold : AppTextStyles.caption,
          ),
          Text(
            value,
            style: (bold ? AppTextStyles.priceMedium : AppTextStyles.numericBody)
                .copyWith(
              color: valueColor,
              decoration: strikethrough ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
