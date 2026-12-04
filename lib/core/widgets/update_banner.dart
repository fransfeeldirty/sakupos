import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/date_formatter.dart';
import '../utils/update_checker.dart';
import 'status_pill.dart';
import 'touch_button.dart';

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateInfo info,
) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      return Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.infoSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const FaIcon(
                        FontAwesomeIcons.circleExclamation,
                        size: 18,
                        color: AppColors.info,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pembaruan Aplikasi Tersedia',
                              style: AppTextStyles.h2),
                          Text(
                            'Versi saat ini v${info.currentVersion} → Versi baru v${info.latestVersion}',
                            style: AppTextStyles.numericCaption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      label: info.tagName,
                      tone: StatusTone.info,
                      tabular: true,
                    ),
                    if (info.publishedAt != null)
                      StatusPill(
                        label: formatTanggalId(info.publishedAt!.toLocal()),
                        tone: StatusTone.neutral,
                        tabular: true,
                      ),
                  ],
                ),
                if (info.releaseNotes.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Catatan Pembaruan', style: AppTextStyles.captionMedium),
                  const SizedBox(height: 6),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 180),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHover,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        info.releaseNotes,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: 'Nanti',
                      variant: TouchButtonVariant.outline,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 10),
                    TouchButton(
                      label: 'Unduh Pembaruan',
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.info,
                      onPressed: () async {
                        final uri = Uri.tryParse(info.downloadUrl);
                        if (uri != null) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Non-intrusive notification bar shown when a newer GitHub Release is detected.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(updateControllerProvider);
    final info = updateState.availableUpdate;
    if (!updateState.shouldShowBanner || info == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.infoSoft,
        border: Border(
          bottom: BorderSide(
            color: AppColors.info.withValues(alpha: 0.25),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          const FaIcon(
            FontAwesomeIcons.circleExclamation,
            size: 14,
            color: AppColors.info,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pembaruan aplikasi v${info.latestVersion} tersedia (saat ini v${info.currentVersion}). Lakukan update untuk fitur dan perbaikan terbaru.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.captionMedium.copyWith(
                color: AppColors.info,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 10),
          TouchButton(
            label: 'Update',
            variant: TouchButtonVariant.info,
            minHeight: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            onPressed: () => showAppUpdateDialog(context, info),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Tutup sementara',
            constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
            padding: EdgeInsets.zero,
            icon: const FaIcon(
              FontAwesomeIcons.xmark,
              size: 13,
              color: AppColors.info,
            ),
            onPressed: () {
              ref.read(updateControllerProvider.notifier).dismissBanner();
            },
          ),
        ],
      ),
    );
  }
}
