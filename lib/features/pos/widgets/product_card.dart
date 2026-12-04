import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/order_type_toggle.dart';
import '../../../core/widgets/status_pill.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.name,
    required this.subtitle,
    required this.categoryLabel,
    required this.price,
    required this.stock,
    required this.orderType,
    required this.inCartQty,
    required this.onTap,
    this.isBundle = false,
    this.savingsAmount = 0,
  });

  final String name;
  final String subtitle;
  final String categoryLabel;
  final int price;
  final int stock;
  final OrderType orderType;
  final int inCartQty;
  final VoidCallback? onTap;
  final bool isBundle;
  final int savingsAmount;

  @override
  Widget build(BuildContext context) {
    final isOutOfStock = stock <= 0;
    final isLowStock = stock >= 1 && stock <= 3;

    final stockPill = isOutOfStock
        ? const StatusPill(label: 'Habis', tone: StatusTone.danger)
        : isLowStock
            ? StatusPill(
                label: 'Sisa $stock',
                tone: StatusTone.warning,
                tabular: true,
              )
            : StatusPill(
                label: 'Stok $stock',
                tone: StatusTone.neutral,
                tabular: true,
              );

    final borderColor = inCartQty > 0
        ? AppColors.brandPrimary
        : isBundle
            ? AppColors.brandAccent.withValues(alpha: 0.45)
            : AppColors.border;

    return Opacity(
      opacity: isOutOfStock ? 0.55 : 1.0,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: isOutOfStock ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: borderColor,
                width: inCartQty > 0 ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row: category / bundle tag + cart badge
                Row(
                  children: [
                    if (isBundle)
                      const StatusPill(
                        label: 'BUNDLING',
                        tone: StatusTone.accent,
                        icon: FontAwesomeIcons.layerGroup,
                      )
                    else
                      StatusPill(
                        label: categoryLabel,
                        tone: StatusTone.neutral,
                      ),
                    const Spacer(),
                    if (inCartQty > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.brandPrimary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$inCartQty×',
                          style: AppTextStyles.label.copyWith(
                            color: Colors.white,
                            fontFeatures: AppTextStyles.tabular,
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 8),

                // Name + Description (flexible so card never overflows vertically)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.h3.copyWith(fontSize: 14),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                if (isBundle && savingsAmount > 0) ...[
                  const SizedBox(height: 4),
                  StatusPill(
                    label: 'Hemat ${formatRupiah(savingsAmount)}',
                    tone: StatusTone.success,
                    tabular: true,
                  ),
                ],

                const SizedBox(height: 8),

                // Bottom row: Price + Stock badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        formatRupiah(price),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.priceMedium.copyWith(
                          color: orderType == OrderType.online
                              ? AppColors.online
                              : AppColors.brandPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    stockPill,
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
