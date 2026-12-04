import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class SeporsiLogo extends StatelessWidget {
  const SeporsiLogo({
    super.key,
    this.subtitle,
    this.compact = false,
    this.large = false,
  });

  final String? subtitle;
  final bool compact;
  final bool large;

  @override
  Widget build(BuildContext context) {
    if (large) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/seporsi_logo.png',
            height: 112,
            fit: BoxFit.contain,
            semanticLabel: 'Logo Kafe Seporsi',
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: AppTextStyles.captionMedium.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/images/seporsi_logo.png',
          height: compact ? 38 : 46,
          fit: BoxFit.contain,
          semanticLabel: 'Logo Kafe Seporsi',
        ),
        if (subtitle != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              subtitle!,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textSecondary,
                fontSize: 10.5,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
