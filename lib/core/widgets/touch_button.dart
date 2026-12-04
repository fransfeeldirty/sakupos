import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

enum TouchButtonVariant {
  primary,
  accent,
  outline,
  subtle,
  success,
  info,
  danger,
}

/// Touch-first button guaranteeing >= 44px touch height per NFR-3.
class TouchButton extends StatelessWidget {
  const TouchButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = TouchButtonVariant.primary,
    this.expanded = false,
    this.minHeight = 46,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FaIconData? icon;
  final TouchButtonVariant variant;
  final bool expanded;
  final double minHeight;
  final EdgeInsetsGeometry padding;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;

    final (bg, fg, borderColor) = switch (variant) {
      TouchButtonVariant.primary => (
          AppColors.brandPrimary,
          Colors.white,
          AppColors.brandPrimary,
        ),
      TouchButtonVariant.accent => (
          AppColors.brandAccent,
          Colors.white,
          AppColors.brandAccent,
        ),
      TouchButtonVariant.outline => (
          AppColors.surface,
          AppColors.textPrimary,
          AppColors.borderStrong,
        ),
      TouchButtonVariant.subtle => (
          AppColors.surfaceSubtle,
          AppColors.textPrimary,
          AppColors.border,
        ),
      TouchButtonVariant.success => (
          AppColors.success,
          Colors.white,
          AppColors.success,
        ),
      TouchButtonVariant.info => (
          AppColors.info,
          Colors.white,
          AppColors.info,
        ),
      TouchButtonVariant.danger => (
          AppColors.danger,
          Colors.white,
          AppColors.danger,
        ),
    };

    final child = Row(
      mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(fg),
            ),
          ),
          const SizedBox(width: 8),
        ] else if (icon != null) ...[
          FaIcon(icon, size: 15, color: enabled ? fg : AppColors.textMuted),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySemiBold.copyWith(
              color: enabled ? fg : AppColors.textMuted,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    );

    final button = Material(
      color: enabled ? bg : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight, minWidth: 44),
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: enabled ? borderColor : AppColors.border,
              width: 1,
            ),
          ),
          alignment: expanded ? Alignment.center : null,
          child: expanded
              ? child
              : Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: child,
                ),
        ),
      ),
    );

    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}
