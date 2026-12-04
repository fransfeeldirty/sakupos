import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/update_checker.dart';
import '../../core/widgets/seporsi_logo.dart';
import '../../core/widgets/update_banner.dart';
import 'auth_controller.dart';

class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key});

  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends ConsumerState<PinLockScreen> {
  String _pin = '';
  bool _showErrorSlots = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _onDigitTap(String digit) async {
    final auth = ref.read(authControllerProvider);
    if (auth.isLockedOut || auth.isVerifying || _pin.length >= 6) return;

    ref.read(authControllerProvider.notifier).clearError();
    setState(() {
      _showErrorSlots = false;
      _pin += digit;
    });

    if (_pin.length == 6) {
      final submitted = _pin;
      final ok =
          await ref.read(authControllerProvider.notifier).loginWithPin(submitted);
      if (!mounted) return;
      if (!ok) {
        setState(() {
          _showErrorSlots = true;
          _pin = '';
        });
      }
    }
  }

  void _onBackspace() {
    final auth = ref.read(authControllerProvider);
    if (auth.isLockedOut || auth.isVerifying || _pin.isEmpty) return;
    setState(() {
      _showErrorSlots = false;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    final auth = ref.read(authControllerProvider);
    if (auth.isLockedOut || auth.isVerifying) return;
    ref.read(authControllerProvider.notifier).clearError();
    setState(() {
      _showErrorSlots = false;
      _pin = '';
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final char = event.character;
    if (char != null && RegExp(r'^[0-9]$').hasMatch(char)) {
      _onDigitTap(char);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.backspace) {
      _onBackspace();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.delete) {
      _onClear();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final updateState = ref.watch(updateControllerProvider);
    final disabled = auth.isLockedOut || auth.isVerifying;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: AppColors.bgCanvas,
        body: SafeArea(
          child: Column(
            children: [
              const UpdateBanner(),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 22,
                        ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border, width: 1),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SeporsiLogo(
                        subtitle: 'Mini POS & CMS',
                        large: true,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Masukkan 6 Digit PIN',
                        style: AppTextStyles.h2,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Gunakan PIN kasir atau administrator untuk masuk',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 22),

                      // 6 PIN slots
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(6, (index) {
                          final filled = index < _pin.length;
                          final isError = _showErrorSlots || auth.isLockedOut;
                          return Padding(
                            padding: EdgeInsets.only(right: index == 5 ? 0 : 10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              width: 48,
                              height: 54,
                              decoration: BoxDecoration(
                                color: isError
                                    ? AppColors.dangerSoft
                                    : filled
                                        ? AppColors.brandAccentSoft
                                        : AppColors.surfaceHover,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isError
                                      ? AppColors.danger
                                      : filled
                                          ? AppColors.brandPrimary
                                          : AppColors.borderStrong,
                                  width: filled || isError ? 1.5 : 1,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: filled
                                  ? Container(
                                      width: 12,
                                      height: 12,
                                      decoration: const BoxDecoration(
                                        color: AppColors.brandPrimary,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  : null,
                            ),
                          );
                        }),
                      ),

                      const SizedBox(height: 16),

                      // Status / Error / Lockout banner (fixed minHeight to avoid jump)
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Center(
                          child: auth.isLockedOut
                              ? _StatusBanner(
                                  text:
                                      'Numpad dikunci sementara. Coba lagi dalam ${auth.remainingLockSeconds} detik.',
                                  isError: true,
                                  icon: FontAwesomeIcons.lock,
                                )
                              : auth.errorMessage != null
                                  ? _StatusBanner(
                                      text: auth.errorMessage!,
                                      isError: true,
                                      icon: FontAwesomeIcons.circleExclamation,
                                    )
                                  : Text(
                                      'v${updateState.currentVersion} • Mode 100% Offline • Data tersimpan lokal',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.textMuted,
                                        fontFeatures: AppTextStyles.tabular,
                                      ),
                                    ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Touch Numpad (64px height per key)
                      _buildNumpadRow(['1', '2', '3'], disabled),
                      const SizedBox(height: 10),
                      _buildNumpadRow(['4', '5', '6'], disabled),
                      const SizedBox(height: 10),
                      _buildNumpadRow(['7', '8', '9'], disabled),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _NumpadKey(
                              label: 'Hapus',
                              isAction: true,
                              disabled: disabled,
                              onTap: _onClear,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _NumpadKey(
                              label: '0',
                              disabled: disabled,
                              onTap: () => _onDigitTap('0'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _NumpadKey(
                              icon: FontAwesomeIcons.deleteLeft,
                              semanticLabel: 'Backspace',
                              isAction: true,
                              disabled: disabled,
                              onTap: _onBackspace,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNumpadRow(List<String> digits, bool disabled) {
    return Row(
      children: [
        for (var i = 0; i < digits.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _NumpadKey(
              label: digits[i],
              disabled: disabled,
              onTap: () => _onDigitTap(digits[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.text,
    required this.isError,
    required this.icon,
  });

  final String text;
  final bool isError;
  final FaIconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isError ? AppColors.dangerSoft : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isError
              ? AppColors.danger.withValues(alpha: 0.3)
              : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          FaIcon(
            icon,
            size: 14,
            color: isError ? AppColors.danger : AppColors.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.captionMedium.copyWith(
                color: isError ? AppColors.danger : AppColors.textSecondary,
                fontFeatures: AppTextStyles.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NumpadKey extends StatelessWidget {
  const _NumpadKey({
    this.label,
    this.icon,
    this.semanticLabel,
    this.isAction = false,
    required this.disabled,
    required this.onTap,
  });

  final String? label;
  final FaIconData? icon;
  final String? semanticLabel;
  final bool isAction;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel ?? label,
      child: Material(
        color: disabled
            ? AppColors.surfaceSubtle
            : isAction
                ? AppColors.surfaceSubtle
                : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: disabled ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: disabled ? AppColors.border : AppColors.borderStrong,
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: icon != null
                ? FaIcon(
                    icon,
                    size: 18,
                    color: disabled ? AppColors.textMuted : AppColors.textPrimary,
                  )
                : Text(
                    label ?? '',
                    style: (isAction
                            ? AppTextStyles.bodySemiBold
                            : AppTextStyles.h1)
                        .copyWith(
                      color:
                          disabled ? AppColors.textMuted : AppColors.textPrimary,
                      fontFeatures: AppTextStyles.tabular,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
