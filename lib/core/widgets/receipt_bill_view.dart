import 'package:flutter/material.dart';

import '../../data/repositories/backup_repository.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';
import '../utils/platform_file.dart';

class ReceiptBillLine {
  const ReceiptBillLine({
    required this.itemName,
    required this.unitPrice,
    required this.qty,
    required this.lineTotal,
    this.isBundle = false,
  });

  final String itemName;
  final int unitPrice;
  final int qty;
  final int lineTotal;
  final bool isBundle;
}

/// Reusable 100% offline thermal-style receipt preview widget (58mm or 80mm).
/// Used both in POS/History BillPreviewModal and CMS Live Preview.
class ReceiptBillView extends StatelessWidget {
  const ReceiptBillView({
    super.key,
    required this.brand,
    required this.invoiceNo,
    required this.createdAt,
    required this.cashierName,
    required this.orderType,
    required this.paymentMethod,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.totalAmount,
    required this.cashReceived,
    required this.changeAmount,
    this.status = 'completed',
    this.voidedByName,
    this.voidedAt,
    this.voidReason = '',
  });

  final BrandSettings brand;
  final String invoiceNo;
  final DateTime createdAt;
  final String cashierName;
  final String orderType; // 'dine_in' | 'online'
  final String paymentMethod; // 'cash' | 'qris'
  final List<ReceiptBillLine> items;
  final int subtotal;
  final int discountAmount;
  final int totalAmount;
  final int cashReceived;
  final int changeAmount;
  final String status; // 'completed' | 'voided'
  final String? voidedByName;
  final DateTime? voidedAt;
  final String voidReason;

  double get _paperWidth => brand.billPaperWidth == '80mm' ? 360.0 : 300.0;

  @override
  Widget build(BuildContext context) {
    final isVoided = status == 'voided';
    final isCash = paymentMethod == 'cash';
    final hasAddress = brand.storeAddress.trim().isNotEmpty;
    final hasPhone = brand.storePhone.trim().isNotEmpty;
    final hasFooter = brand.receiptFooter.trim().isNotEmpty;

    return Container(
      width: _paperWidth,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Brand Header
          if (brand.billShowLogo) ...[
            Center(
              child: KeyedSubtree(
                key: const Key('receipt_bill_logo'),
                child: _buildLogo(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            brand.storeName,
            textAlign: TextAlign.center,
            style: AppTextStyles.h2.copyWith(fontSize: 17),
          ),
          if (brand.storeTagline.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              brand.storeTagline.trim(),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
          if (hasAddress) ...[
            const SizedBox(height: 4),
            Text(
              brand.storeAddress.trim(),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],
          if (hasPhone) ...[
            const SizedBox(height: 2),
            Text(
              brand.storePhone.trim(),
              textAlign: TextAlign.center,
              style: AppTextStyles.numericCaption.copyWith(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],

          if (isVoided) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    'VOID (DIBATALKAN)',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  if (voidedByName != null && voidedByName!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Oleh: $voidedByName${voidedAt != null ? ' • ${formatTanggalWaktuId(voidedAt!)}' : ''}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.numericCaption.copyWith(
                        color: AppColors.danger,
                        fontSize: 11,
                      ),
                    ),
                  ],
                  if (voidReason.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Alasan: ${voidReason.trim()}',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: 12),
          const _DashedDivider(),
          const SizedBox(height: 10),

          // Metadata
          _MetaRow(label: 'No. Nota', value: invoiceNo, boldValue: true),
          _MetaRow(label: 'Waktu', value: formatTanggalWaktuId(createdAt)),
          _MetaRow(label: 'Kasir', value: cashierName),
          _MetaRow(
            label: 'Pesanan',
            value:
                '${orderType == 'online' ? 'Online' : 'Dine In'} • ${isCash ? 'Cash' : 'QRIS'}',
          ),

          const SizedBox(height: 10),
          const _DashedDivider(),
          const SizedBox(height: 10),

          // Items
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _BillItemRow(item: items[i], isVoided: isVoided),
          ],

          const SizedBox(height: 12),
          const _DashedDivider(),
          const SizedBox(height: 10),

          // Totals
          _SummaryRow(label: 'Subtotal', value: formatRupiah(subtotal)),
          if (discountAmount > 0)
            _SummaryRow(
              label: 'Diskon',
              value: '-${formatRupiah(discountAmount)}',
              valueColor: AppColors.success,
            ),
          const SizedBox(height: 4),
          _SummaryRow(
            label: 'Total Bayar',
            value: formatRupiah(totalAmount),
            bold: true,
            strikethrough: isVoided,
            valueColor: isVoided ? AppColors.danger : AppColors.brandPrimary,
          ),
          if (isCash) ...[
            const SizedBox(height: 4),
            _SummaryRow(
              label: 'Uang Diterima',
              value: formatRupiah(cashReceived),
            ),
            _SummaryRow(
              label: 'Kembalian',
              value: formatRupiah(changeAmount),
            ),
          ],

          if (hasFooter) ...[
            const SizedBox(height: 14),
            const _DashedDivider(),
            const SizedBox(height: 12),
            Text(
              brand.receiptFooter.trim(),
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLogo() {
    if (brand.hasCustomLogo) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 56, maxWidth: 120),
        child: buildLocalImageWidget(
          brand.logoPath,
          height: 52,
          fit: BoxFit.contain,
        ),
      );
    }
    if (brand.usesDefaultSeporsiLogo) {
      return Image.asset(
        'assets/images/sakupos_icon.png',
        height: 44,
        fit: BoxFit.contain,
      );
    }
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.brandPrimary,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        brand.monogram,
        style: AppTextStyles.h3.copyWith(color: Colors.white),
      ),
    );
  }
}

class _DashedDivider extends StatelessWidget {
  const _DashedDivider();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final count = (constraints.maxWidth / 8).floor().clamp(8, 60);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count,
            (_) => Container(
              width: 4,
              height: 1,
              color: AppColors.borderStrong,
            ),
          ),
        );
      },
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    this.boldValue = false,
  });

  final String label;
  final String value;
  final bool boldValue;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textSecondary,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: (boldValue
                      ? AppTextStyles.captionMedium
                      : AppTextStyles.numericCaption)
                  .copyWith(
                color: AppColors.textPrimary,
                fontWeight: boldValue ? FontWeight.w600 : FontWeight.w400,
                fontSize: 11.5,
                fontFeatures: AppTextStyles.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillItemRow extends StatelessWidget {
  const _BillItemRow({
    required this.item,
    required this.isVoided,
  });

  final ReceiptBillLine item;
  final bool isVoided;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.isBundle ? '[PAKET] ${item.itemName}' : item.itemName,
                style: AppTextStyles.bodySemiBold.copyWith(fontSize: 12.5),
              ),
              const SizedBox(height: 1),
              Text(
                '${formatRupiah(item.unitPrice)} x ${item.qty}',
                style: AppTextStyles.numericCaption.copyWith(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          formatRupiah(item.lineTotal),
          style: AppTextStyles.numericBody.copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            decoration: isVoided ? TextDecoration.lineThrough : null,
            color: isVoided ? AppColors.textMuted : AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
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
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              label,
              style: (bold ? AppTextStyles.bodySemiBold : AppTextStyles.caption)
                  .copyWith(
                fontSize: bold ? 13 : 11.5,
                color: bold ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            textAlign: TextAlign.right,
            style:
                (bold ? AppTextStyles.priceMedium : AppTextStyles.numericBody)
                    .copyWith(
              fontSize: bold ? 14 : 11.5,
              color: valueColor ?? AppColors.textPrimary,
              decoration: strikethrough ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }
}
