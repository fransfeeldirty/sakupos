import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/apk_installer.dart';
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
    barrierDismissible: false,
    builder: (_) => _AppUpdateDialog(info: info),
  );
}

enum _UpdateDialogStage {
  idle,
  downloading,
  readyToInstall,
  permissionRequired,
  error,
}

class _AppUpdateDialog extends StatefulWidget {
  const _AppUpdateDialog({required this.info});

  final AppUpdateInfo info;

  @override
  State<_AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<_AppUpdateDialog> {
  _UpdateDialogStage _stage = _UpdateDialogStage.idle;
  int _receivedBytes = 0;
  int _totalBytes = -1;
  String? _downloadedFilePath;
  String? _errorMessage;
  ApkDownloadToken? _cancelToken;

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  Future<void> _startUpdate() async {
    // Non-Android platforms (Web / Windows) fallback to opening the download URL
    if (!supportsInAppApkInstall ||
        !widget.info.downloadUrl.toLowerCase().endsWith('.apk')) {
      final uri = Uri.tryParse(widget.info.downloadUrl);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final token = ApkDownloadToken();
    setState(() {
      _cancelToken = token;
      _stage = _UpdateDialogStage.downloading;
      _receivedBytes = 0;
      _totalBytes = -1;
      _errorMessage = null;
    });

    try {
      final filePath = await downloadApkFile(
        url: widget.info.downloadUrl,
        tagName: widget.info.tagName,
        cancelToken: token,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _receivedBytes = received;
            _totalBytes = total;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadedFilePath = filePath;
        _stage = _UpdateDialogStage.readyToInstall;
      });
      await _launchInstaller();
    } on DownloadCancelledException {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateDialogStage.idle;
        _receivedBytes = 0;
        _totalBytes = -1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateDialogStage.error;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _launchInstaller() async {
    final path = _downloadedFilePath;
    if (path == null) return;
    try {
      final result = await triggerNativeApkInstall(path);
      if (!mounted) return;
      setState(() {
        _stage = result == ApkInstallResult.permissionRequired
            ? _UpdateDialogStage.permissionRequired
            : _UpdateDialogStage.readyToInstall;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _UpdateDialogStage.error;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final hasKnownTotal = _totalBytes > 0;
    final double? progress = hasKnownTotal
        ? (_receivedBytes / _totalBytes).clamp(0.0, 1.0)
        : null;
    final percentText =
        progress != null ? '${(progress * 100).round()}%' : '...';

    return PopScope(
      canPop: _stage != _UpdateDialogStage.downloading,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _stage == _UpdateDialogStage.error
                            ? AppColors.dangerSoft
                            : AppColors.infoSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: FaIcon(
                        _stage == _UpdateDialogStage.error
                            ? FontAwesomeIcons.circleExclamation
                            : FontAwesomeIcons.sliders,
                        size: 16,
                        color: _stage == _UpdateDialogStage.error
                            ? AppColors.danger
                            : AppColors.info,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _stage == _UpdateDialogStage.downloading
                                ? 'Mengunduh Pembaruan...'
                                : 'Pembaruan Aplikasi Tersedia',
                            style: AppTextStyles.h2,
                          ),
                          Text(
                            'v${info.currentVersion} → v${info.latestVersion}',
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

                // Stage-specific body
                if (_stage == _UpdateDialogStage.downloading) ...[
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHover,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Mengunduh paket pembaruan',
                              style: AppTextStyles.bodySemiBold,
                            ),
                            Text(
                              percentText,
                              style: AppTextStyles.priceSmall.copyWith(
                                color: AppColors.info,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            minHeight: 10,
                            value: progress,
                            backgroundColor: AppColors.surfaceSubtle,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppColors.info,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          hasKnownTotal
                              ? '${_formatBytes(_receivedBytes)} / ${_formatBytes(_totalBytes)}'
                              : 'Terunduh ${_formatBytes(_receivedBytes)}...',
                          style: AppTextStyles.numericCaption,
                        ),
                      ],
                    ),
                  ),
                ] else if (_stage == _UpdateDialogStage.permissionRequired) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warningSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.warning.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      'File pembaruan sudah selesai diunduh. Aktifkan izin "Izinkan dari sumber ini" untuk Kafe Seporsi POS pada pengaturan Android yang terbuka, lalu ketuk Pasang Sekarang.',
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ] else if (_stage == _UpdateDialogStage.readyToInstall) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.successSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      'Unduhan v${info.latestVersion} selesai! Ikuti jendela pemasangan Android untuk memperbarui aplikasi tanpa menghapus data.',
                      style: AppTextStyles.captionMedium.copyWith(
                        color: AppColors.success,
                      ),
                    ),
                  ),
                ] else ...[
                  if (info.releaseNotes.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Catatan Pembaruan',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    Container(
                      constraints: const BoxConstraints(maxHeight: 170),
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
                  if (_stage == _UpdateDialogStage.error &&
                      _errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.dangerSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: AppTextStyles.captionMedium.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                    ),
                  ],
                ],

                const SizedBox(height: 20),

                // Actions footer
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (_stage == _UpdateDialogStage.downloading)
                      TouchButton(
                        label: 'Batalkan Unduhan',
                        variant: TouchButtonVariant.outline,
                        onPressed: () {
                          _cancelToken?.cancel();
                        },
                      )
                    else if (_stage == _UpdateDialogStage.permissionRequired ||
                        _stage == _UpdateDialogStage.readyToInstall) ...[
                      TouchButton(
                        label: 'Tutup',
                        variant: TouchButtonVariant.outline,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 10),
                      TouchButton(
                        label: 'Pasang Sekarang',
                        icon: FontAwesomeIcons.check,
                        variant: TouchButtonVariant.success,
                        onPressed: _launchInstaller,
                      ),
                    ] else ...[
                      TouchButton(
                        label: 'Nanti',
                        variant: TouchButtonVariant.outline,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 10),
                      TouchButton(
                        label: _stage == _UpdateDialogStage.error
                            ? 'Coba Lagi'
                            : supportsInAppApkInstall
                                ? 'Unduh & Pasang'
                                : 'Unduh Pembaruan',
                        icon: FontAwesomeIcons.check,
                        variant: TouchButtonVariant.info,
                        onPressed: _startUpdate,
                      ),
                    ],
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
