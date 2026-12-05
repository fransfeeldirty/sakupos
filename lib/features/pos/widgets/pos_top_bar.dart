import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/order_type_toggle.dart';
import '../../../core/widgets/seporsi_logo.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../core/widgets/touch_button.dart';
import '../../auth/auth_controller.dart';
import '../pos_controller.dart';
import 'today_history_modal.dart';

class PosTopBar extends ConsumerWidget {
  const PosTopBar({super.key});

  Future<void> _handleSwitchUser(
    BuildContext context,
    WidgetRef ref,
    bool cartNotEmpty,
  ) async {
    if (cartNotEmpty) {
      final confirm = await showConfirmDialog(
        context,
        title: 'Ganti User / Kunci Kasir?',
        message:
            'Keranjang saat ini masih berisi item yang belum dibayar. Yakin ingin mengunci kasir dan mengosongkan keranjang?',
        confirmLabel: 'Ya, Kunci Kasir',
        destructive: true,
      );
      if (!confirm) return;
      ref.read(posControllerProvider.notifier).clearCart();
    }
    ref.read(authControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).session;
    final posState = ref.watch(posControllerProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 1024;

    return Container(
      height: 68,
      padding: EdgeInsets.symmetric(horizontal: isWide ? 20 : 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          bottom: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          SeporsiLogo(compact: !isWide),
          if (isWide) ...[
            const SizedBox(width: 20),
            Container(width: 1, height: 28, color: AppColors.border),
            const SizedBox(width: 16),
          ] else
            const SizedBox(width: 10),

          Expanded(
            child: session == null
                ? const SizedBox.shrink()
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isWide) ...[
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: session.isAdmin
                                ? AppColors.brandAccentSoft
                                : AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: FaIcon(
                            FontAwesomeIcons.user,
                            size: 13,
                            color: session.isAdmin
                                ? AppColors.brandAccent
                                : AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySemiBold.copyWith(
                                fontSize: 13,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 2),
                            StatusPill(
                              label: isWide
                                  ? session.roleLabel
                                  : (session.isAdmin ? 'Admin' : 'Staff'),
                              tone: session.isAdmin
                                  ? StatusTone.accent
                                  : StatusTone.neutral,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),

          const SizedBox(width: 8),

          OrderTypeToggle(
            value: posState.orderType,
            onChanged: (type) {
              ref.read(posControllerProvider.notifier).setOrderType(type);
            },
          ),

          SizedBox(width: isWide ? 10 : 8),
          TouchButton(
            label: 'Riwayat',
            icon: FontAwesomeIcons.receipt,
            variant: TouchButtonVariant.outline,
            minHeight: 44,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 14 : 10,
              vertical: 10,
            ),
            onPressed: () => showTodayHistoryModal(context),
          ),

          // FR-POS-01: CMS button ONLY rendered when role == admin
          if (session?.isAdmin == true) ...[
            SizedBox(width: isWide ? 12 : 8),
            TouchButton(
              label: isWide ? 'CMS Admin' : 'CMS',
              icon: FontAwesomeIcons.sliders,
              variant: TouchButtonVariant.outline,
              minHeight: 44,
              padding: EdgeInsets.symmetric(
                horizontal: isWide ? 16 : 12,
                vertical: 10,
              ),
              onPressed: () => context.go('/cms/menu'),
            ),
          ],

          SizedBox(width: isWide ? 10 : 8),
          TouchButton(
            label: isWide ? 'Ganti User' : 'Kunci',
            icon: FontAwesomeIcons.lock,
            variant: TouchButtonVariant.subtle,
            minHeight: 44,
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 16 : 12,
              vertical: 10,
            ),
            onPressed: () =>
                _handleSwitchUser(context, ref, posState.items.isNotEmpty),
          ),
        ],
      ),
    );
  }
}
