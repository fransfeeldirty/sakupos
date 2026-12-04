import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/order_type_toggle.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';

class CartPanel extends ConsumerStatefulWidget {
  const CartPanel({
    super.key,
    required this.onPayCash,
    required this.onPayQris,
    this.isBottomSheet = false,
  });

  final VoidCallback onPayCash;
  final VoidCallback onPayQris;
  final bool isBottomSheet;

  @override
  ConsumerState<CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends ConsumerState<CartPanel> {
  bool _showCustomDiscount = false;
  String _customType = 'fixed'; // 'fixed' | 'percent'
  final TextEditingController _customValueController = TextEditingController();

  @override
  void dispose() {
    _customValueController.dispose();
    super.dispose();
  }

  void _showStockWarning(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.warning,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _confirmClearCart() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Kosongkan Keranjang?',
      message: 'Seluruh item dan diskon pada transaksi ini akan dihapus.',
      confirmLabel: 'Kosongkan',
      destructive: true,
    );
    if (!ok) return;
    _customValueController.clear();
    setState(() => _showCustomDiscount = false);
    ref.read(posControllerProvider.notifier).clearCart();
  }

  void _applyCustomInput(String raw) {
    final parsed = parseRupiahInput(raw);
    ref.read(posControllerProvider.notifier).setCustomDiscount(
          type: _customType,
          value: parsed,
        );
  }

  @override
  Widget build(BuildContext context) {
    final posState = ref.watch(posControllerProvider);
    final session = ref.watch(authControllerProvider).session;
    final isAdmin = session?.isAdmin ?? false;
    final discounts = ref.watch(roleDiscountsProvider).value ?? const [];
    final products =
        ref.watch(activeProductsProvider).value ?? const <ProductWithCategory>[];
    final liveStockMap = {
      for (final p in products) p.product.id: p.product.stock,
    };

    // Reset local custom field when cart gets cleared after checkout
    if (posState.items.isEmpty && _customValueController.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _customValueController.clear();
          setState(() => _showCustomDiscount = false);
        }
      });
    }

    final discountErr = posState.discountError;

    return Container(
      color: AppColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cart Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Row(
              children: [
                Text('Keranjang', style: AppTextStyles.h2),
                const SizedBox(width: 8),
                Flexible(
                  child: StatusPill(
                    label: '${posState.totalItemCount} item',
                    tone: posState.items.isEmpty
                        ? StatusTone.neutral
                        : posState.orderType == OrderType.online
                            ? StatusTone.online
                            : StatusTone.accent,
                    tabular: true,
                  ),
                ),
                const Spacer(),
                if (posState.items.isNotEmpty)
                  TextButton.icon(
                    onPressed: _confirmClearCart,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const FaIcon(
                      FontAwesomeIcons.trash,
                      size: 12,
                      color: AppColors.danger,
                    ),
                    label: Text(
                      'Kosongkan',
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.danger,
                      ),
                    ),
                  ),
                if (widget.isBottomSheet)
                  IconButton(
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),

          // Cart Items List
          Expanded(
            child: posState.items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: const FaIcon(
                              FontAwesomeIcons.receipt,
                              size: 22,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Keranjang masih kosong',
                            style: AppTextStyles.h3.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ketuk menu atau paket bundling di sebelah kiri untuk mulai transaksi.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    itemCount: posState.items.length,
                    separatorBuilder: (_, _) => const Divider(height: 16),
                    itemBuilder: (context, index) {
                      final item = posState.items[index];
                      final unitPrice = item.unitPrice(posState.orderType);
                      final lineTotal = item.lineTotal(posState.orderType);

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (item.itemType == 'bundle') ...[
                                      const StatusPill(
                                        label: 'PAKET',
                                        tone: StatusTone.accent,
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.bodySemiBold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${formatRupiah(unitPrice)} × ${item.qty}',
                                  style: AppTextStyles.numericCaption,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Stepper (- qty +)
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _QtyIconButton(
                                  icon: FontAwesomeIcons.minus,
                                  onTap: () => ref
                                      .read(posControllerProvider.notifier)
                                      .decrementItem(item.key),
                                ),
                                SizedBox(
                                  width: 28,
                                  child: Text(
                                    '${item.qty}',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.numericBody.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                _QtyIconButton(
                                  icon: FontAwesomeIcons.plus,
                                  accent: true,
                                  onTap: () {
                                    final err = ref
                                        .read(posControllerProvider.notifier)
                                        .incrementItem(item.key, liveStockMap);
                                    if (err != null) _showStockWarning(err);
                                  },
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(width: 10),

                          // Line total
                          SizedBox(
                            width: 86,
                            child: Text(
                              formatRupiah(lineTotal),
                              textAlign: TextAlign.right,
                              style: AppTextStyles.priceSmall,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
          ),

          // Discount & Totals Footer
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            decoration: const BoxDecoration(
              color: AppColors.surfaceHover,
              border: Border(
                top: BorderSide(color: AppColors.border, width: 1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Discount Section
                Row(
                  children: [
                    const FaIcon(
                      FontAwesomeIcons.tag,
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text('Diskon', style: AppTextStyles.captionMedium),
                    const Spacer(),
                    if (discountErr != null)
                      StatusPill(
                        label: discountErr,
                        tone: StatusTone.danger,
                      )
                    else if (posState.discount.isActive)
                      GestureDetector(
                        onTap: () {
                          _customValueController.clear();
                          setState(() => _showCustomDiscount = false);
                          ref
                              .read(posControllerProvider.notifier)
                              .clearDiscount();
                        },
                        child: Text(
                          'Hapus Diskon',
                          style: AppTextStyles.captionMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),

                // Preset discount chips + Admin Custom toggle
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final d in discounts) ...[
                        _DiscountChip(
                          label: d.type == 'percent'
                              ? '${d.name} (${d.value}%)'
                              : '${d.name} (${formatRupiah(d.value)})',
                          selected: posState.discount.presetId == d.id,
                          onTap: posState.items.isEmpty
                              ? null
                              : () {
                                  setState(() => _showCustomDiscount = false);
                                  _customValueController.clear();
                                  ref
                                      .read(posControllerProvider.notifier)
                                      .togglePresetDiscount(d);
                                },
                        ),
                        const SizedBox(width: 6),
                      ],
                      // Admin-only custom discount chip
                      if (isAdmin)
                        _DiscountChip(
                          label: 'Custom',
                          icon: FontAwesomeIcons.pen,
                          selected:
                              _showCustomDiscount || posState.discount.isCustom,
                          onTap: posState.items.isEmpty
                              ? null
                              : () {
                                  setState(() {
                                    _showCustomDiscount = !_showCustomDiscount;
                                  });
                                  if (!_showCustomDiscount) {
                                    _customValueController.clear();
                                    ref
                                        .read(posControllerProvider.notifier)
                                        .clearDiscount();
                                  } else {
                                    ref
                                        .read(posControllerProvider.notifier)
                                        .setCustomDiscount(
                                          type: _customType,
                                          value: parseRupiahInput(
                                            _customValueController.text,
                                          ),
                                        );
                                  }
                                },
                        ),
                    ],
                  ),
                ),

                // Admin Custom Discount Input (Rp | %)
                if (isAdmin && _showCustomDiscount && posState.items.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        height: 44,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ModeSwitchChip(
                              label: 'Rp',
                              selected: _customType == 'fixed',
                              onTap: () {
                                setState(() => _customType = 'fixed');
                                _applyCustomInput(_customValueController.text);
                              },
                            ),
                            _ModeSwitchChip(
                              label: '%',
                              selected: _customType == 'percent',
                              onTap: () {
                                setState(() => _customType = 'percent');
                                _applyCustomInput(_customValueController.text);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 44,
                          child: TextField(
                            controller: _customValueController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            onChanged: _applyCustomInput,
                            style: AppTextStyles.numericBody.copyWith(
                              color: discountErr != null
                                  ? AppColors.danger
                                  : AppColors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: _customType == 'percent'
                                  ? '0 - 100'
                                  : 'Nominal Rp',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              fillColor: discountErr != null
                                  ? AppColors.dangerSoft
                                  : AppColors.surface,
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: discountErr != null
                                      ? AppColors.danger
                                      : AppColors.borderStrong,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: BorderSide(
                                  color: discountErr != null
                                      ? AppColors.danger
                                      : AppColors.brandPrimary,
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),

                // Subtotal & Discount Rows
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Subtotal', style: AppTextStyles.caption),
                    Text(
                      formatRupiah(posState.subtotal),
                      style: AppTextStyles.numericBody,
                    ),
                  ],
                ),
                if (posState.discountAmount > 0) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Diskon${posState.discount.presetName != null ? ' (${posState.discount.presetName})' : ''}',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                      Text(
                        '-${formatRupiah(posState.discountAmount)}',
                        style: AppTextStyles.numericBody.copyWith(
                          color: AppColors.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Bayar', style: AppTextStyles.h3),
                    Text(
                      formatRupiah(posState.totalAmount),
                      style: AppTextStyles.priceLarge,
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Checkout Buttons (Cash & QRIS) — disabled when cart empty or discount invalid
                Row(
                  children: [
                    Expanded(
                      child: TouchButton(
                        label: 'Cash',
                        icon: FontAwesomeIcons.moneyBillWave,
                        variant: TouchButtonVariant.success,
                        minHeight: 50,
                        expanded: true,
                        onPressed: posState.canCheckout ? widget.onPayCash : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TouchButton(
                        label: 'QRIS',
                        icon: FontAwesomeIcons.qrcode,
                        variant: TouchButtonVariant.info,
                        minHeight: 50,
                        expanded: true,
                        onPressed: posState.canCheckout ? widget.onPayQris : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyIconButton extends StatelessWidget {
  const _QtyIconButton({
    required this.icon,
    required this.onTap,
    this.accent = false,
  });

  final FaIconData icon;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 34,
        height: 36,
        decoration: BoxDecoration(
          color: accent ? AppColors.brandAccentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: FaIcon(
          icon,
          size: 11,
          color: accent ? AppColors.brandAccent : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _DiscountChip extends StatelessWidget {
  const _DiscountChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final FaIconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: selected
          ? AppColors.successSoft
          : enabled
              ? AppColors.surface
              : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? AppColors.success
                  : enabled
                      ? AppColors.borderStrong
                      : AppColors.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                FaIcon(
                  icon,
                  size: 11,
                  color: selected
                      ? AppColors.success
                      : enabled
                          ? AppColors.textSecondary
                          : AppColors.textMuted,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AppTextStyles.captionMedium.copyWith(
                  color: selected
                      ? AppColors.success
                      : enabled
                          ? AppColors.textPrimary
                          : AppColors.textMuted,
                  fontFeatures: AppTextStyles.tabular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeSwitchChip extends StatelessWidget {
  const _ModeSwitchChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: AppTextStyles.captionMedium.copyWith(
            color: selected ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
