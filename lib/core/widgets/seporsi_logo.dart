import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/backup_repository.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/platform_file.dart';

/// Dynamic brand logo widget driven by [brandSettingsProvider].
/// Renders:
/// 1. Uploaded custom logo + brand name when configured in CMS Settings.
/// 2. Built-in Seporsi artwork when still using default "Kafe Seporsi" brand.
/// 3. Crisp Espresso monogram badge + custom brand name when renamed without custom logo.
class SeporsiLogo extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = ref.watch(brandSettingsProvider).value ?? const BrandSettings();
    final effectiveSubtitle = subtitle ?? brand.storeTagline;

    if (large) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (brand.hasCustomLogo) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: buildLocalImageWidget(
                brand.logoPath,
                height: 80,
                width: 220,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              brand.storeName,
              textAlign: TextAlign.center,
              style: AppTextStyles.h1.copyWith(color: AppColors.brandPrimary),
            ),
          ] else if (brand.usesDefaultSeporsiLogo) ...[
            Image.asset(
              'assets/images/sakupos_logo.png',
              height: 54,
              fit: BoxFit.contain,
              semanticLabel: 'Logo ${brand.storeName}',
            ),
          ] else ...[
            _BrandMonogram(monogram: brand.monogram, size: 64, fontSize: 24),
            const SizedBox(height: 10),
            Text(
              brand.storeName,
              textAlign: TextAlign.center,
              style: AppTextStyles.h1.copyWith(color: AppColors.brandPrimary),
            ),
          ],
          if (effectiveSubtitle.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              effectiveSubtitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.captionMedium.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ],
        ],
      );
    }

    // Default built-in SakuPOS artwork (no custom logo, still default brand name)
    if (brand.usesDefaultSeporsiLogo) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/sakupos_logo.png',
            height: compact ? 28 : 36,
            fit: BoxFit.contain,
            semanticLabel: 'Logo ${brand.storeName}',
          ),
          if (subtitle != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      );
    }

    // Custom logo or custom brand name -> clean logo/monogram + stacked title & optional subtitle
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (brand.hasCustomLogo)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: buildLocalImageWidget(
              brand.logoPath,
              height: compact ? 36 : 40,
              width: compact ? 36 : 40,
              fit: BoxFit.contain,
            ),
          )
        else
          _BrandMonogram(
            monogram: brand.monogram,
            size: compact ? 34 : 38,
            fontSize: compact ? 13 : 15,
          ),
        const SizedBox(width: 9),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                brand.storeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (compact ? AppTextStyles.h3 : AppTextStyles.h2).copyWith(
                  color: AppColors.brandPrimary,
                  fontWeight: FontWeight.w700,
                  height: 1.15,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 10.5,
                    height: 1.15,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BrandMonogram extends StatelessWidget {
  const _BrandMonogram({
    required this.monogram,
    required this.size,
    required this.fontSize,
  });

  final String monogram;
  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.brandPrimary,
        borderRadius: BorderRadius.circular(size * 0.26),
      ),
      alignment: Alignment.center,
      child: Text(
        monogram,
        style: AppTextStyles.h2.copyWith(
          color: Colors.white,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.0,
        ),
      ),
    );
  }
}
