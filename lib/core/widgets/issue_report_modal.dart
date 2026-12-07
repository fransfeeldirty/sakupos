import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../utils/issue_reporter.dart';
import 'status_pill.dart';
import 'touch_button.dart';

/// Opens an in-app modal allowing users to submit Bug Reports or Feature Requests
/// directly via the Cloudflare Worker relay (or fallback to pre-filled GitHub Issue).
Future<void> showIssueReportModal(
  BuildContext context, {
  required String appVersion,
  bool initialIsFeature = false,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _IssueReportDialog(
      appVersion: appVersion,
      initialIsFeature: initialIsFeature,
    ),
  );
}

class _IssueReportDialog extends StatefulWidget {
  const _IssueReportDialog({
    required this.appVersion,
    required this.initialIsFeature,
  });

  final String appVersion;
  final bool initialIsFeature;

  @override
  State<_IssueReportDialog> createState() => _IssueReportDialogState();
}

class _IssueReportDialogState extends State<_IssueReportDialog> {
  late bool _isFeature = widget.initialIsFeature;
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  bool _submitting = false;
  String? _error;
  IssueSubmitResult? _result;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (title.length < 3) {
      setState(() => _error = 'Judul laporan minimal 3 karakter.');
      return;
    }
    if (desc.length < 5) {
      setState(() => _error = 'Deskripsi laporan minimal 5 karakter.');
      return;
    }

    final size = MediaQuery.sizeOf(context);
    final screenLabel = '${size.width.round()}x${size.height.round()}';

    setState(() {
      _submitting = true;
      _error = null;
    });

    if (isIssueRelayConfigured) {
      try {
        final res = await submitIssueViaRelay(
          title: title,
          description: desc,
          contact: _contactCtrl.text.trim(),
          appVersion: widget.appVersion,
          screenSize: screenLabel,
          isFeatureRequest: _isFeature,
        );
        if (!mounted) return;
        setState(() {
          _submitting = false;
          _result = res;
        });
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _submitting = false;
          _error = e.toString();
        });
      }
      return;
    }

    // Fallback when Cloudflare Worker URL is not configured yet
    final ok = await openGithubIssueReport(
      appVersion: widget.appVersion,
      screenSize: screenLabel,
      customTitle: title,
      customDescription: desc,
      contact: _contactCtrl.text.trim(),
      isFeatureRequest: _isFeature,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _submitting = false;
        _error = 'Gagal membuka browser GitHub. Pastikan perangkat online.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final errCount = AppErrorLog.count;
    final platform = detectPlatformLabel();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _result != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.successSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: const FaIcon(
                            FontAwesomeIcons.check,
                            size: 18,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Laporan Terkirim!', style: AppTextStyles.h2),
                              Text(
                                'Terima kasih sudah membantu mengembangkan SakuPOS.',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHover,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        _result!.issueNumber > 0
                            ? 'Laporan Anda tercatat otomatis di GitHub sebagai Issue #${_result!.issueNumber}.'
                            : 'Laporan Anda sudah tercatat di GitHub Issues.',
                        style: AppTextStyles.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TouchButton(
                          label: 'Tutup',
                          variant: TouchButtonVariant.primary,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: _isFeature
                                ? AppColors.infoSoft
                                : AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: FaIcon(
                            _isFeature
                                ? FontAwesomeIcons.lightbulb
                                : FontAwesomeIcons.triangleExclamation,
                            size: 16,
                            color: _isFeature
                                ? AppColors.info
                                : AppColors.warning,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isFeature
                                    ? 'Usulkan Fitur Baru'
                                    : 'Laporkan Bug / Masalah',
                                style: AppTextStyles.h2,
                              ),
                              Text(
                                isIssueRelayConfigured
                                    ? 'Terkirim langsung ke GitHub Issues tanpa perlu login.'
                                    : 'Otomatis mengisi form GitHub Issues di browser.',
                                style: AppTextStyles.caption,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const FaIcon(
                            FontAwesomeIcons.xmark,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          onPressed: _submitting
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Type switcher
                    Row(
                      children: [
                        Expanded(
                          child: TouchButton(
                            label: 'Laporan Bug',
                            icon: FontAwesomeIcons.triangleExclamation,
                            variant: !_isFeature
                                ? TouchButtonVariant.primary
                                : TouchButtonVariant.outline,
                            minHeight: 40,
                            expanded: true,
                            onPressed: _submitting
                                ? null
                                : () => setState(() => _isFeature = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TouchButton(
                            label: 'Usulan Fitur',
                            icon: FontAwesomeIcons.lightbulb,
                            variant: _isFeature
                                ? TouchButtonVariant.primary
                                : TouchButtonVariant.outline,
                            minHeight: 40,
                            expanded: true,
                            onPressed: _submitting
                                ? null
                                : () => setState(() => _isFeature = true),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    Text('Judul Singkat', style: AppTextStyles.captionMedium),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _titleCtrl,
                      maxLength: 120,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: _isFeature
                            ? 'Contoh: Tambah fitur buka/tutup shift kasir'
                            : 'Contoh: Tombol bayar QRIS tidak muncul di tablet',
                      ),
                    ),
                    const SizedBox(height: 10),

                    Text(
                      _isFeature ? 'Detail Usulan Fitur' : 'Deskripsi & Cara Reproduksi',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 4,
                      maxLength: 2000,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: _isFeature
                            ? 'Jelaskan kebutuhan toko dan alur fitur yang diinginkan...'
                            : 'Ceritakan langkah yang dilakukan sebelum error muncul...',
                      ),
                    ),
                    const SizedBox(height: 10),

                    Text(
                      'Nama / Username GitHub (Opsional, tampil publik)',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _contactCtrl,
                      maxLength: 60,
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText:
                            'Contoh: Budi atau @username (jangan masukkan nomor HP)',
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Catatan: Laporan akan tampil di GitHub Issues publik. Mohon jangan mencantumkan nomor HP atau data pribadi.',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        StatusPill(
                          label: 'v${widget.appVersion}',
                          tone: StatusTone.neutral,
                          tabular: true,
                        ),
                        StatusPill(
                          label: platform,
                          tone: StatusTone.neutral,
                        ),
                        if (!_isFeature && errCount > 0)
                          StatusPill(
                            label: '+ $errCount log error lokal otomatis dilampirkan',
                            tone: StatusTone.warning,
                          ),
                      ],
                    ),

                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.dangerSoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _error!,
                          style: AppTextStyles.captionMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TouchButton(
                          label: 'Batal',
                          variant: TouchButtonVariant.outline,
                          onPressed: _submitting
                              ? null
                              : () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 10),
                        TouchButton(
                          label: isIssueRelayConfigured
                              ? 'Kirim Laporan'
                              : 'Lanjut ke GitHub',
                          icon: FontAwesomeIcons.check,
                          variant: TouchButtonVariant.primary,
                          loading: _submitting,
                          onPressed: _submit,
                        ),
                      ],
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
