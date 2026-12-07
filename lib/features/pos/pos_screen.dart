import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/touch_button.dart';
import '../../core/widgets/update_banner.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/shift_repository.dart';
import 'pos_controller.dart';
import 'widgets/bill_preview_modal.dart';
import 'widgets/cart_panel.dart';
import 'widgets/cash_payment_modal.dart';
import 'widgets/catalog_panel.dart';
import 'widgets/pos_top_bar.dart';
import 'widgets/qris_payment_modal.dart';
import 'widgets/shift_modals.dart';

class PosScreen extends ConsumerWidget {
  const PosScreen({super.key});

  Future<bool> _ensureActiveShift(BuildContext context, WidgetRef ref) async {
    final current = ref.read(activeShiftProvider).value ??
        await ref.read(shiftRepositoryProvider).getActiveShift();
    if (current != null) return true;
    if (!context.mounted) return false;
    final opened = await showOpenShiftModal(context);
    return opened != null;
  }

  Future<void> _openCashModal(
    BuildContext context,
    WidgetRef ref, {
    bool closeSheetAfter = false,
  }) async {
    if (!await _ensureActiveShift(context, ref) || !context.mounted) return;
    final total = ref.read(posControllerProvider).totalAmount;
    final tx = await showDialog<Transaction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CashPaymentModal(totalAmount: total),
    );
    if (tx != null && context.mounted) {
      if (closeSheetAfter) Navigator.of(context).pop();
      _handlePostCheckout(context, ref, tx);
    }
  }

  Future<void> _openQrisModal(
    BuildContext context,
    WidgetRef ref, {
    bool closeSheetAfter = false,
  }) async {
    if (!await _ensureActiveShift(context, ref) || !context.mounted) return;
    final total = ref.read(posControllerProvider).totalAmount;
    final tx = await showDialog<Transaction>(
      context: context,
      barrierDismissible: false,
      builder: (_) => QrisPaymentModal(totalAmount: total),
    );
    if (tx != null && context.mounted) {
      if (closeSheetAfter) Navigator.of(context).pop();
      _handlePostCheckout(context, ref, tx);
    }
  }

  void _handlePostCheckout(BuildContext context, WidgetRef ref, Transaction tx) {
    final brand = ref.read(brandSettingsProvider).value ?? const BrandSettings();
    _showSuccessSnack(context, tx);
    if (brand.billAutoPreview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          showBillPreviewModal(context, transaction: tx);
        }
      });
    }
  }

  void _showSuccessSnack(BuildContext context, Transaction tx) {
    final changeInfo = tx.paymentMethod == 'cash'
        ? ' • Kembalian ${formatRupiah(tx.changeAmount)}'
        : ' • QRIS Lunas';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Lihat Bill',
            textColor: Colors.white,
            onPressed: () {
              if (context.mounted) {
                showBillPreviewModal(context, transaction: tx);
              }
            },
          ),
          content: Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.check,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Transaksi ${tx.invoiceNo} berhasil! Total ${formatRupiah(tx.totalAmount)}$changeInfo',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: Colors.white,
                    fontFeatures: AppTextStyles.tabular,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  void _openCartBottomSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetCtx) {
        return SizedBox(
          height: MediaQuery.sizeOf(sheetCtx).height * 0.85,
          child: CartPanel(
            isBottomSheet: true,
            onPayCash: () =>
                _openCashModal(sheetCtx, ref, closeSheetAfter: true),
            onPayQris: () =>
                _openQrisModal(sheetCtx, ref, closeSheetAfter: true),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final isLandscapeSplit = width >= 1024;
    final posState = ref.watch(posControllerProvider);
    final shiftAsync = ref.watch(activeShiftProvider);
    final needsOpening = shiftAsync.hasValue && shiftAsync.value == null;

    return Scaffold(
      backgroundColor: AppColors.bgCanvas,
      body: SafeArea(
        child: Column(
          children: [
            const UpdateBanner(),
            const PosTopBar(),
            if (needsOpening)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warningSoft,
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.warning.withValues(alpha: 0.28),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.cashRegister,
                      size: 14,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Shift kasir belum dibuka. Catat modal awal (Opening) sebelum memproses pembayaran.',
                        style: AppTextStyles.captionMedium.copyWith(
                          color: AppColors.warning,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TouchButton(
                      label: 'Buka Shift Sekarang',
                      variant: TouchButtonVariant.accent,
                      minHeight: 34,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      onPressed: () => showOpenShiftModal(context),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: isLandscapeSplit
                  ? Row(
                      children: [
                        const Expanded(flex: 65, child: CatalogPanel()),
                        Container(width: 1, color: AppColors.border),
                        SizedBox(
                          width: width >= 1200 ? 440 : 380,
                          child: CartPanel(
                            onPayCash: () => _openCashModal(context, ref),
                            onPayQris: () => _openQrisModal(context, ref),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        const Expanded(child: CatalogPanel()),
                        // Compact/Portrait bottom summary bar -> opens Slide-over Cart Sheet
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.surface,
                            border: Border(
                              top: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${posState.totalItemCount} item di keranjang',
                                      style: AppTextStyles.caption,
                                    ),
                                    Text(
                                      formatRupiah(posState.totalAmount),
                                      style: AppTextStyles.priceLarge,
                                    ),
                                  ],
                                ),
                              ),
                              TouchButton(
                                label: 'Lihat Keranjang',
                                icon: FontAwesomeIcons.receipt,
                                variant: TouchButtonVariant.primary,
                                onPressed: () =>
                                    _openCartBottomSheet(context, ref),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
