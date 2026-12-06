import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/db/app_database.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';

/// FR-PAY-01: Modal Pembayaran Cash (Tunai) with quick-cash chips, touch numpad,
/// automatic change calculation, and atomic checkout trigger.
class CashPaymentModal extends ConsumerStatefulWidget {
  const CashPaymentModal({
    super.key,
    required this.totalAmount,
  });

  final int totalAmount;

  @override
  ConsumerState<CashPaymentModal> createState() => _CashPaymentModalState();
}

class _CashPaymentModalState extends ConsumerState<CashPaymentModal> {
  final FocusNode _focusNode = FocusNode();
  String _rawInput = '';
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _submitting) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final char = event.character;
    if (char != null && RegExp(r'^[0-9]$').hasMatch(char)) {
      _appendDigits(char);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _backspace();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete) {
      _setAmount(0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (_isSufficient) {
        _confirm();
      }
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  int get _cashReceived => int.tryParse(_rawInput) ?? 0;
  int get _changeAmount => _cashReceived - widget.totalAmount;
  bool get _isSufficient => _cashReceived >= widget.totalAmount;

  void _appendDigits(String digits) {
    if (_submitting) return;
    final next = _rawInput + digits;
    // Cap at 10 digits (~9.9B Rupiah)
    if (next.length > 10) return;
    final normalized = next.replaceFirst(RegExp(r'^0+'), '');
    setState(() {
      _error = null;
      _rawInput = normalized;
    });
  }

  void _setAmount(int amount) {
    if (_submitting) return;
    setState(() {
      _error = null;
      _rawInput = amount <= 0 ? '' : amount.toString();
    });
  }

  void _backspace() {
    if (_submitting || _rawInput.isEmpty) return;
    setState(() {
      _error = null;
      _rawInput = _rawInput.substring(0, _rawInput.length - 1);
    });
  }

  Future<void> _confirm() async {
    if (!_isSufficient || _submitting) return;
    final session = ref.read(authControllerProvider).session;
    if (session == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final tx = await ref
          .read(posControllerProvider.notifier)
          .completeCheckout(
            session: session,
            paymentMethod: 'cash',
            cashReceived: _cashReceived,
          );
      if (mounted) {
        Navigator.of(context).pop<Transaction>(tx);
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
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWide = screenWidth >= 760;

    final leftColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Total Tagihan Box
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceHover,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total Tagihan', style: AppTextStyles.caption),
              const SizedBox(height: 4),
              Text(
                formatRupiah(widget.totalAmount),
                style: AppTextStyles.display.copyWith(
                  color: AppColors.brandPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Uang Diterima Display
        Text('Uang Diterima', style: AppTextStyles.captionMedium),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isSufficient ? AppColors.success : AppColors.brandPrimary,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatRupiah(_cashReceived),
                style: AppTextStyles.h1.copyWith(
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
              if (_rawInput.isNotEmpty)
                InkWell(
                  onTap: () => _setAmount(0),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 14,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Quick-cash chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _QuickCashChip(
              label: 'Uang Pas',
              highlight: true,
              onTap: () => _setAmount(widget.totalAmount),
            ),
            _QuickCashChip(
              label: 'Rp 10.000',
              onTap: () => _setAmount(10000),
            ),
            _QuickCashChip(
              label: 'Rp 20.000',
              onTap: () => _setAmount(20000),
            ),
            _QuickCashChip(
              label: 'Rp 50.000',
              onTap: () => _setAmount(50000),
            ),
            _QuickCashChip(
              label: 'Rp 100.000',
              onTap: () => _setAmount(100000),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // Kembalian Box
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _isSufficient ? AppColors.successSoft : AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isSufficient
                  ? AppColors.success.withValues(alpha: 0.35)
                  : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isSufficient ? 'Kembalian' : 'Kurang',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: _isSufficient
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
              Text(
                formatRupiah(_isSufficient ? _changeAmount : _changeAmount.abs()),
                style: AppTextStyles.h2.copyWith(
                  color: _isSufficient
                      ? AppColors.success
                      : AppColors.textSecondary,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ],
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
      ],
    );

    final numpadColumn = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildPadRow(['1', '2', '3']),
        const SizedBox(height: 8),
        _buildPadRow(['4', '5', '6']),
        const SizedBox(height: 8),
        _buildPadRow(['7', '8', '9']),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _PadButton(
                label: '000',
                onTap: () => _appendDigits('000'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PadButton(
                label: '0',
                onTap: () => _appendDigits('0'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PadButton(
                icon: FontAwesomeIcons.deleteLeft,
                onTap: _backspace,
              ),
            ),
          ],
        ),
      ],
    );

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: isWide ? 740 : 460),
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
                      color: AppColors.successSoft,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: const FaIcon(
                      FontAwesomeIcons.moneyBillWave,
                      size: 16,
                      color: AppColors.success,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pembayaran Cash (Tunai)', style: AppTextStyles.h2),
                        Text(
                          'Masukkan nominal uang yang diterima dari pelanggan',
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
              const SizedBox(height: 20),
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 55, child: leftColumn),
                    const SizedBox(width: 24),
                    Expanded(flex: 45, child: numpadColumn),
                  ],
                )
              else ...[
                leftColumn,
                const SizedBox(height: 16),
                numpadColumn,
              ],
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    onPressed:
                        _submitting ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 12),
                  TouchButton(
                    label: 'Konfirmasi & Selesai',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.success,
                    loading: _submitting,
                    onPressed: _isSufficient ? _confirm : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildPadRow(List<String> keys) {
    return Row(
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _PadButton(
              label: keys[i],
              onTap: () => _appendDigits(keys[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickCashChip extends StatelessWidget {
  const _QuickCashChip({
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlight ? AppColors.brandAccentSoft : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: highlight
                  ? AppColors.brandAccent.withValues(alpha: 0.4)
                  : AppColors.borderStrong,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.captionMedium.copyWith(
              color: highlight ? AppColors.brandAccent : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTextStyles.tabular,
            ),
          ),
        ),
      ),
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({
    this.label,
    this.icon,
    required this.onTap,
  });

  final String? label;
  final FaIconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceHover,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.borderStrong),
          ),
          alignment: Alignment.center,
          child: icon != null
              ? FaIcon(icon, size: 17, color: AppColors.textPrimary)
              : Text(
                  label ?? '',
                  style: AppTextStyles.h2.copyWith(
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
        ),
      ),
    );
  }
}
