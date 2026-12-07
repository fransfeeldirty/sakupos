import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/apk_installer.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/issue_reporter.dart';
import '../../core/utils/platform_file.dart';
import '../../core/utils/update_checker.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/issue_report_modal.dart';
import '../../core/widgets/receipt_bill_view.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../core/widgets/update_banner.dart';
import '../../data/repositories/backup_repository.dart';
import '../auth/auth_controller.dart';
import '../pos/pos_controller.dart';

const String _kSaweriaUrl = 'https://saweria.co/harisiskandarmuda20';
const String _kSociaBuzzUrl = 'https://sociabuzz.com/harismuda/tribe';

final _appSettingsProvider = StreamProvider<Map<String, String>>((ref) {
  return ref.watch(backupRepositoryProvider).watchSettings();
});

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _busyBackup = false;
  bool _busyRestore = false;

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.danger : AppColors.success,
        ),
      );
  }

  Future<void> _openBrandModal() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _BrandSettingsDialog(),
    );
  }

  Future<void> _openBillTemplateModal() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _BillTemplateSettingsDialog(),
    );
  }

  Future<void> _openQrisModal() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _QrisSettingsDialog(),
    );
  }

  Future<void> _openLanguageModal() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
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
                        FontAwesomeIcons.globe,
                        size: 16,
                        color: AppColors.info,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bahasa Aplikasi', style: AppTextStyles.h2),
                          Text(
                            'Pilih bahasa tampilan kasir dan CMS.',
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
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Bahasa Indonesia (Active)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.brandPrimary,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bahasa Indonesia',
                              style: AppTextStyles.bodySemiBold,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Bahasa utama aplikasi (Default)',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      const StatusPill(
                        label: 'Aktif',
                        tone: StatusTone.success,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // English (Coming Soon)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHover,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'English',
                              style: AppTextStyles.bodySemiBold.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Dukungan Bahasa Inggris sedang dalam pengembangan.',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const StatusPill(
                        label: 'Coming Soon',
                        tone: StatusTone.warning,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: 'Tutup',
                      variant: TouchButtonVariant.primary,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pinHomeShortcut(BrandSettings brand) async {
    try {
      final ok = await pinBrandHomeShortcut(
        label: brand.storeName,
        iconPath: brand.hasCustomLogo ? brand.logoPath : null,
      );
      if (ok) {
        _showSnack(
          'Permintaan shortcut "${brand.storeName}" dikirim. Konfirmasi pada dialog beranda Android.',
        );
      } else {
        _showSnack(
          'Launcher perangkat ini tidak mendukung pembuatan shortcut beranda otomatis.',
          isError: true,
        );
      }
    } catch (e) {
      _showSnack('Gagal membuat shortcut beranda: $e', isError: true);
    }
  }

  Future<void> _backupDatabase() async {
    if (_busyBackup) return;
    setState(() => _busyBackup = true);
    try {
      final savedPath =
          await ref.read(backupRepositoryProvider).createDatabaseBackup();
      _showSnack('Backup berhasil disimpan: $savedPath');
    } catch (e) {
      _showSnack('Gagal backup database: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _restoreDatabase() async {
    if (_busyRestore) return;
    if (!ref.read(backupRepositoryProvider).supportsSqliteFileBackup) {
      _showSnack(
        'Restore file .sqlite hanya tersedia pada versi tablet/desktop (Android & Windows).',
        isError: true,
      );
      return;
    }
    final picked = await FilePicker.pickFile(type: FileType.any);
    if (picked == null || !mounted) return;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Restore Database Lokal?',
      message:
          'Seluruh data transaksi, menu, dan user saat ini akan digantikan oleh file "${picked.name}". Setelah selesai, sesi akan dikunci untuk memuat ulang data.',
      confirmLabel: 'Ya, Restore Sekarang',
      destructive: true,
    );
    if (!confirmed) return;

    setState(() => _busyRestore = true);
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        throw BackupException('Gagal membaca file backup.');
      }
      await ref.read(backupRepositoryProvider).restoreDatabaseFromBytes(bytes);
      ref.read(posControllerProvider.notifier).clearCart();
      ref.read(authControllerProvider.notifier).logout();
    } catch (e) {
      if (mounted) {
        setState(() => _busyRestore = false);
        _showSnack('Gagal restore database: $e', isError: true);
      }
    }
  }

  Future<void> _checkUpdates() async {
    final info = await ref
        .read(updateControllerProvider.notifier)
        .checkForUpdates(resetDismiss: true);
    if (!mounted) return;
    if (info != null) {
      await showAppUpdateDialog(context, info);
    } else {
      _showSnack(
        'Aplikasi sudah menggunakan versi terbaru (v${ref.read(updateControllerProvider).currentVersion}) atau perangkat sedang offline.',
      );
    }
  }

  Future<void> _launchExternalUrl(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      _showSnack(
        'Tidak dapat membuka tautan. Pastikan perangkat terhubung internet.',
        isError: true,
      );
    }
  }

  Future<void> _openDonation() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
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
                        color: AppColors.brandAccentSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const FaIcon(
                        FontAwesomeIcons.heart,
                        size: 16,
                        color: AppColors.brandAccent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Dukung Pengembangan', style: AppTextStyles.h2),
                          Text(
                            'Opsional & sukarela - pilih platform favorit Anda',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'SakuPOS 100% gratis & open-source tanpa batasan fitur. Dukungan sukarela Anda membantu pemeliharaan dan pengembangan fitur baru untuk UMKM.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 18),
                TouchButton(
                  label: 'Dukung via Saweria',
                  icon: FontAwesomeIcons.heart,
                  variant: TouchButtonVariant.outline,
                  expanded: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _launchExternalUrl(_kSaweriaUrl);
                  },
                ),
                const SizedBox(height: 10),
                TouchButton(
                  label: 'Dukung via SociaBuzz',
                  icon: FontAwesomeIcons.heart,
                  variant: TouchButtonVariant.outline,
                  expanded: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _launchExternalUrl(_kSociaBuzzUrl);
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: 'Tutup',
                      variant: TouchButtonVariant.subtle,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);
    final updateState = ref.watch(updateControllerProvider);
    final hasQrisFile = hasValidQrisImage(brand.qrisImagePath);
    final errCount = AppErrorLog.count;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pengaturan', style: AppTextStyles.h1),
              const SizedBox(height: 4),
              Text(
                'Kelola identitas toko, pembayaran QRIS, cadangan data, dan pembaruan aplikasi.',
                style: AppTextStyles.caption,
              ),
              const SizedBox(height: 24),

              // Group 1: Identitas & Tampilan Toko
              _SettingsSectionLabel(title: 'Identitas & Tampilan'),
              const SizedBox(height: 8),
              _SettingsGroupCard(
                children: [
                  _SettingsActionTile(
                    leading: _BrandMiniPreview(brand: brand),
                    title: 'Identitas & Branding Aplikasi',
                    subtitle:
                        '${brand.storeName} • ${brand.storeTagline} • Prefix ${brand.invoicePrefix}',
                    actionLabel: 'Atur Brand',
                    actionIcon: FontAwesomeIcons.pen,
                    onPressed: _openBrandModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.receipt,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: 'Template Struk & Logo Bill',
                    subtitle:
                        'Preview bill offline (${brand.billPaperWidth}) • Logo ${brand.billShowLogo ? 'aktif' : 'sembunyi'} • Auto-preview ${brand.billAutoPreview ? 'aktif' : 'nonaktif'}',
                    badge: StatusPill(
                      label: brand.billPaperWidth,
                      tone: StatusTone.neutral,
                      tabular: true,
                    ),
                    actionLabel: 'Atur Bill',
                    actionIcon: FontAwesomeIcons.receipt,
                    onPressed: _openBillTemplateModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.globe,
                    iconBg: AppColors.infoSoft,
                    iconColor: AppColors.info,
                    title: 'Bahasa Aplikasi',
                    subtitle: 'Bahasa Indonesia (English: Coming Soon)',
                    badge: const StatusPill(
                      label: 'ID',
                      tone: StatusTone.neutral,
                    ),
                    actionLabel: 'Atur Bahasa',
                    onPressed: _openLanguageModal,
                  ),
                  if (supportsHomeShortcut)
                    _SettingsActionTile(
                      icon: FontAwesomeIcons.plus,
                      iconBg: AppColors.brandAccentSoft,
                      iconColor: AppColors.brandAccent,
                      title: 'Shortcut Beranda Android',
                      subtitle:
                          'Tambahkan ikon "${brand.storeName}" ke layar beranda perangkat.',
                      actionLabel: 'Buat Shortcut',
                      onPressed: () => _pinHomeShortcut(brand),
                    ),
                ],
              ),

              const SizedBox(height: 22),

              // Group 2: Pembayaran & Data Lokal
              _SettingsSectionLabel(title: 'Pembayaran & Data Lokal'),
              const SizedBox(height: 8),
              _SettingsGroupCard(
                children: [
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.qrcode,
                    iconBg: AppColors.infoSoft,
                    iconColor: AppColors.info,
                    title: 'QRIS Merchant Offline',
                    subtitle: brand.qrisNmid.isNotEmpty
                        ? 'NMID: ${brand.qrisNmid}'
                        : (hasQrisFile
                            ? 'Gambar QRIS custom tersimpan di perangkat.'
                            : 'Belum ada gambar QRIS custom (menggunakan placeholder).'),
                    badge: StatusPill(
                      label: hasQrisFile ? 'Aktif' : 'Default',
                      tone: hasQrisFile ? StatusTone.success : StatusTone.neutral,
                    ),
                    actionLabel: 'Atur QRIS',
                    actionIcon: FontAwesomeIcons.qrcode,
                    onPressed: _openQrisModal,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.floppyDisk,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: 'Backup Database (.sqlite)',
                    subtitle:
                        'Simpan salinan penuh menu, transaksi, dan laporan secara offline.',
                    actionLabel: 'Backup',
                    actionVariant: TouchButtonVariant.accent,
                    loading: _busyBackup,
                    onPressed: _backupDatabase,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.rotateLeft,
                    iconBg: AppColors.surfaceSubtle,
                    iconColor: AppColors.textSecondary,
                    title: 'Restore Database (.sqlite)',
                    subtitle:
                        'Pulihkan seluruh data toko dari file cadangan .sqlite sebelumnya.',
                    actionLabel: 'Restore',
                    loading: _busyRestore,
                    onPressed: _restoreDatabase,
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // Group 3: Aplikasi & Bantuan
              _SettingsSectionLabel(title: 'Aplikasi & Bantuan'),
              const SizedBox(height: 8),
              _SettingsGroupCard(
                children: [
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.arrowsRotate,
                    iconBg: AppColors.infoSoft,
                    iconColor: AppColors.info,
                    title: 'Pembaruan Aplikasi',
                    subtitle: updateState.availableUpdate != null
                        ? 'Versi baru v${updateState.availableUpdate!.latestVersion} siap diunduh.'
                        : 'Versi saat ini v${updateState.currentVersion} (opsional saat online).',
                    badge: updateState.availableUpdate != null
                        ? StatusPill(
                            label: 'v${updateState.availableUpdate!.latestVersion}',
                            tone: StatusTone.info,
                            tabular: true,
                          )
                        : StatusPill(
                            label: 'v${updateState.currentVersion}',
                            tone: StatusTone.neutral,
                            tabular: true,
                          ),
                    actionLabel: updateState.availableUpdate != null
                        ? 'Update'
                        : 'Cek Update',
                    actionVariant: updateState.availableUpdate != null
                        ? TouchButtonVariant.info
                        : TouchButtonVariant.outline,
                    loading: updateState.isChecking,
                    onPressed: _checkUpdates,
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.triangleExclamation,
                    iconBg: AppColors.warningSoft,
                    iconColor: AppColors.warning,
                    title: 'Laporkan Bug',
                    subtitle: errCount > 0
                        ? '$errCount log error lokal siap dilampirkan otomatis.'
                        : 'Kirim laporan kendala langsung dari aplikasi.',
                    actionLabel: 'Laporkan',
                    onPressed: () => showIssueReportModal(
                      context,
                      appVersion: updateState.currentVersion,
                      initialIsFeature: false,
                    ),
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.lightbulb,
                    iconBg: AppColors.surfaceSubtle,
                    iconColor: AppColors.brandPrimary,
                    title: 'Usulkan Fitur',
                    subtitle:
                        'Punya ide fitur untuk operasional UMKM? Kirim langsung ke developer.',
                    actionLabel: 'Usulkan',
                    onPressed: () => showIssueReportModal(
                      context,
                      appVersion: updateState.currentVersion,
                      initialIsFeature: true,
                    ),
                  ),
                  _SettingsActionTile(
                    icon: FontAwesomeIcons.heart,
                    iconBg: AppColors.brandAccentSoft,
                    iconColor: AppColors.brandAccent,
                    title: 'Dukung Pengembangan (Opsional)',
                    subtitle:
                        'SakuPOS 100% gratis tanpa batasan fitur. Jika merasa terbantu, Anda dapat mendukung secara sukarela via Saweria atau SociaBuzz.',
                    actionLabel: 'Traktir Kopi',
                    actionVariant: TouchButtonVariant.subtle,
                    onPressed: _openDonation,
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

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: AppTextStyles.label.copyWith(
          color: AppColors.textMuted,
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: AppColors.border,
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    this.leading,
    this.icon,
    this.iconBg,
    this.iconColor,
    required this.title,
    required this.subtitle,
    this.badge,
    required this.actionLabel,
    this.actionIcon,
    this.actionVariant = TouchButtonVariant.outline,
    this.loading = false,
    required this.onPressed,
  });

  final Widget? leading;
  final FaIconData? icon;
  final Color? iconBg;
  final Color? iconColor;
  final String title;
  final String subtitle;
  final Widget? badge;
  final String actionLabel;
  final FaIconData? actionIcon;
  final TouchButtonVariant actionVariant;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          leading ??
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg ?? AppColors.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: FaIcon(
                  icon ?? FontAwesomeIcons.gear,
                  size: 16,
                  color: iconColor ?? AppColors.textPrimary,
                ),
              ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: AppTextStyles.bodySemiBold,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 8),
                      badge!,
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyles.caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          TouchButton(
            label: actionLabel,
            icon: actionIcon,
            variant: actionVariant,
            minHeight: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            loading: loading,
            onPressed: onPressed,
          ),
        ],
      ),
    );
  }
}

class _BrandMiniPreview extends StatelessWidget {
  const _BrandMiniPreview({required this.brand});

  final BrandSettings brand;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceHover,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      alignment: Alignment.center,
      child: brand.hasCustomLogo
          ? buildLocalImageWidget(
              brand.logoPath,
              width: 32,
              height: 32,
              fit: BoxFit.contain,
            )
          : brand.usesDefaultSeporsiLogo
              ? Image.asset(
                  'assets/images/sakupos_icon.png',
                  width: 30,
                  height: 30,
                  fit: BoxFit.contain,
                )
              : Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.brandPrimary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    brand.monogram,
                    style: AppTextStyles.captionMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
    );
  }
}

/// Focused modal dialog for editing brand logo, store name, tagline, and invoice prefix.
class _BrandSettingsDialog extends ConsumerStatefulWidget {
  const _BrandSettingsDialog();

  @override
  ConsumerState<_BrandSettingsDialog> createState() =>
      _BrandSettingsDialogState();
}

class _BrandSettingsDialogState extends ConsumerState<_BrandSettingsDialog> {
  final _storeNameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _invoicePrefixCtrl = TextEditingController();
  bool _loaded = false;
  bool _busyBrand = false;
  bool _busyLogo = false;
  String? _error;

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _taglineCtrl.dispose();
    _invoicePrefixCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadLogo() async {
    if (_busyLogo) return;
    setState(() {
      _busyLogo = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        if (mounted) setState(() => _busyLogo = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) setState(() => _error = 'Gagal membaca file logo.');
        return;
      }
      await ref.read(backupRepositoryProvider).saveBrandLogoBytes(
            bytes: bytes,
            fileName: picked.name,
          );
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal mengunggah logo: $e');
    } finally {
      if (mounted) setState(() => _busyLogo = false);
    }
  }

  Future<void> _resetLogo() async {
    await ref.read(backupRepositoryProvider).clearBrandLogo();
  }

  Future<void> _save() async {
    if (_busyBrand) return;
    setState(() {
      _busyBrand = true;
      _error = null;
    });
    try {
      await ref.read(backupRepositoryProvider).saveBrandIdentity(
            storeName: _storeNameCtrl.text,
            storeTagline: _taglineCtrl.text,
            invoicePrefix: _invoicePrefixCtrl.text,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busyBrand = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_loaded && settings.isNotEmpty) {
      _loaded = true;
      _storeNameCtrl.text = brand.storeName;
      _taglineCtrl.text = brand.storeTagline;
      _invoicePrefixCtrl.text = brand.invoicePrefix;
    }

    final previewPrefix = _invoicePrefixCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final invoicePreview =
        '${previewPrefix.isEmpty ? kDefaultInvoicePrefix : previewPrefix}-${toCompactDate(DateTime.now())}-001';

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Identitas & Branding Aplikasi', style: AppTextStyles.h2),
                        Text(
                          'Logo, nama usaha, tagline, dan format nomor nota.',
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
                    onPressed: _busyBrand
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Pure Logo Preview + Upload/Reset
              Row(
                children: [
                  Container(
                    width: 112,
                    height: 88,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHover,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    alignment: Alignment.center,
                    child: brand.hasCustomLogo
                        ? buildLocalImageWidget(
                            brand.logoPath,
                            width: 92,
                            height: 68,
                            fit: BoxFit.contain,
                          )
                        : brand.usesDefaultSeporsiLogo
                            ? Image.asset(
                                'assets/images/sakupos_icon.png',
                                height: 60,
                                fit: BoxFit.contain,
                              )
                            : Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: AppColors.brandPrimary,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  brand.monogram,
                                  style: AppTextStyles.h2.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Logo Toko', style: AppTextStyles.bodySemiBold),
                        const SizedBox(height: 2),
                        Text(
                          'Gunakan gambar PNG/JPG transparan atau rasio kotak.',
                          style: AppTextStyles.caption,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            TouchButton(
                              label: 'Unggah Logo',
                              icon: FontAwesomeIcons.pen,
                              variant: TouchButtonVariant.outline,
                              minHeight: 36,
                              loading: _busyLogo,
                              onPressed: _uploadLogo,
                            ),
                            if (brand.hasCustomLogo)
                              TouchButton(
                                label: 'Reset',
                                icon: FontAwesomeIcons.trash,
                                variant: TouchButtonVariant.subtle,
                                minHeight: 36,
                                onPressed: _resetLogo,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nama Aplikasi / Toko', style: AppTextStyles.captionMedium),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _storeNameCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Contoh: Kedai Kopi Nusantara',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Prefix Nomor Nota', style: AppTextStyles.captionMedium),
                        const SizedBox(height: 4),
                        TextField(
                          controller: _invoicePrefixCtrl,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                          ],
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'INV',
                            counterText: '',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('Tagline / Subjudul', style: AppTextStyles.captionMedium),
              const SizedBox(height: 4),
              TextField(
                controller: _taglineCtrl,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Mini POS & CMS atau Coffee & Bakery',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Format nomor nota: $invoicePreview',
                style: AppTextStyles.numericCaption,
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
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

              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    onPressed: _busyBrand
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Simpan',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.primary,
                    loading: _busyBrand,
                    onPressed: _save,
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

/// Focused modal dialog for managing offline QRIS merchant image and NMID.
class _QrisSettingsDialog extends ConsumerStatefulWidget {
  const _QrisSettingsDialog();

  @override
  ConsumerState<_QrisSettingsDialog> createState() =>
      _QrisSettingsDialogState();
}

class _QrisSettingsDialogState extends ConsumerState<_QrisSettingsDialog> {
  final _nmidCtrl = TextEditingController();
  bool _loaded = false;
  bool _busyQris = false;
  bool _savingNmid = false;
  String? _error;

  @override
  void dispose() {
    _nmidCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadQris() async {
    if (_busyQris) return;
    setState(() {
      _busyQris = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        if (mounted) setState(() => _busyQris = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) setState(() => _error = 'Gagal membaca file gambar QRIS.');
        return;
      }
      await ref.read(backupRepositoryProvider).saveQrisImageBytes(
            bytes: bytes,
            fileName: picked.name,
          );
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal mengunggah QRIS: $e');
    } finally {
      if (mounted) setState(() => _busyQris = false);
    }
  }

  Future<void> _removeQris() async {
    await ref.read(backupRepositoryProvider).clearQrisImage();
  }

  Future<void> _saveNmid() async {
    if (_savingNmid) return;
    setState(() => _savingNmid = true);
    try {
      await ref
          .read(backupRepositoryProvider)
          .setSetting('qris_nmid', _nmidCtrl.text.trim());
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _savingNmid = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_loaded && settings.isNotEmpty) {
      _loaded = true;
      _nmidCtrl.text = brand.qrisNmid;
    }

    final hasQrisFile = hasValidQrisImage(brand.qrisImagePath);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('QRIS Merchant Offline', style: AppTextStyles.h2),
                        Text(
                          'Gambar QRIS ditampilkan saat kasir memilih metode QRIS.',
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
                    onPressed: _savingNmid
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 112,
                    height: 112,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHover,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: buildQrisImageWidget(
                      brand.qrisImagePath,
                      width: 100,
                      height: 100,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Merchant: ${brand.storeName}',
                          style: AppTextStyles.bodySemiBold,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            TouchButton(
                              label: 'Unggah QRIS',
                              icon: FontAwesomeIcons.qrcode,
                              variant: TouchButtonVariant.outline,
                              minHeight: 36,
                              loading: _busyQris,
                              onPressed: _uploadQris,
                            ),
                            if (hasQrisFile)
                              TouchButton(
                                label: 'Hapus',
                                icon: FontAwesomeIcons.trash,
                                variant: TouchButtonVariant.subtle,
                                minHeight: 36,
                                onPressed: _removeQris,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text('NMID QRIS (Opsional)', style: AppTextStyles.captionMedium),
              const SizedBox(height: 4),
              TextField(
                controller: _nmidCtrl,
                decoration: const InputDecoration(
                  hintText: 'ID102003004005',
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 10),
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

              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    onPressed: _savingNmid
                        ? null
                        : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Simpan',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.primary,
                    loading: _savingNmid,
                    onPressed: _saveNmid,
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


/// Focused split-view modal for editing receipt / bill template & store logo
/// with an interactive live offline ReceiptBillView preview.
class _BillTemplateSettingsDialog extends ConsumerStatefulWidget {
  const _BillTemplateSettingsDialog();

  @override
  ConsumerState<_BillTemplateSettingsDialog> createState() =>
      _BillTemplateSettingsDialogState();
}

class _BillTemplateSettingsDialogState
    extends ConsumerState<_BillTemplateSettingsDialog> {
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  bool _showLogo = true;
  String _paperWidth = kDefaultBillPaperWidth;
  bool _autoPreview = false;
  bool _loaded = false;
  bool _busySave = false;
  bool _busyLogo = false;
  String? _error;

  @override
  void dispose() {
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadLogo() async {
    if (_busyLogo) return;
    setState(() {
      _busyLogo = true;
      _error = null;
    });
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        if (mounted) setState(() => _busyLogo = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      await ref.read(backupRepositoryProvider).saveBrandLogoBytes(
            bytes: bytes,
            fileName: picked.name,
          );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busyLogo = false);
    }
  }

  Future<void> _resetLogo() async {
    await ref.read(backupRepositoryProvider).clearBrandLogo();
  }

  Future<void> _save() async {
    if (_busySave) return;
    setState(() {
      _busySave = true;
      _error = null;
    });
    try {
      await ref.read(backupRepositoryProvider).saveBillTemplateSettings(
            storeAddress: _addressCtrl.text,
            storePhone: _phoneCtrl.text,
            receiptFooter: _footerCtrl.text,
            billShowLogo: _showLogo,
            billPaperWidth: _paperWidth,
            billAutoPreview: _autoPreview,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busySave = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_loaded && settings.isNotEmpty) {
      _loaded = true;
      _addressCtrl.text = brand.storeAddress;
      _phoneCtrl.text = brand.storePhone;
      _footerCtrl.text = brand.receiptFooter;
      _showLogo = brand.billShowLogo;
      _paperWidth = brand.billPaperWidth;
      _autoPreview = brand.billAutoPreview;
    }

    final livePreviewBrand = brand.copyWith(
      storeAddress: _addressCtrl.text,
      storePhone: _phoneCtrl.text,
      receiptFooter: _footerCtrl.text,
      billShowLogo: _showLogo,
      billPaperWidth: _paperWidth,
      billAutoPreview: _autoPreview,
    );

    final sampleInvoice =
        '${brand.invoicePrefix}-${toCompactDate(DateTime.now())}-001';

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Template Struk & Logo Bill',
                            style: AppTextStyles.h2),
                        Text(
                          'Atur logo, identitas alamat, dan tampilan struk digital offline secara langsung.',
                          style: AppTextStyles.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    icon: const FaIcon(
                      FontAwesomeIcons.xmark,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    onPressed:
                        _busySave ? null : () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left: Form controls
                    Expanded(
                      flex: 5,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(right: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Logo upload card
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceHover,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  _BrandMiniPreview(brand: brand),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Logo pada Struk',
                                            style: AppTextStyles.bodySemiBold),
                                        Text(
                                          'PNG/JPG/WebP maks 2 MB (sinkron dengan logo aplikasi).',
                                          style: AppTextStyles.caption,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TouchButton(
                                    label: 'Ganti Logo',
                                    icon: FontAwesomeIcons.pen,
                                    variant: TouchButtonVariant.outline,
                                    minHeight: 38,
                                    loading: _busyLogo,
                                    onPressed: _uploadLogo,
                                  ),
                                  if (brand.hasCustomLogo) ...[
                                    const SizedBox(width: 6),
                                    TouchButton(
                                      label: 'Reset',
                                      variant: TouchButtonVariant.subtle,
                                      minHeight: 38,
                                      onPressed: _resetLogo,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            Text('Alamat Toko (Opsional)',
                                style: AppTextStyles.captionMedium),
                            const SizedBox(height: 4),
                            TextField(
                              controller: _addressCtrl,
                              maxLength: 160,
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Contoh: Jl. Merdeka No. 12, Bandung',
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 10),

                            Text('No. Telepon / WhatsApp (Opsional)',
                                style: AppTextStyles.captionMedium),
                            const SizedBox(height: 4),
                            TextField(
                              controller: _phoneCtrl,
                              maxLength: 32,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Contoh: 0812-3456-7890',
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 10),

                            Text('Catatan Footer Struk',
                                style: AppTextStyles.captionMedium),
                            const SizedBox(height: 4),
                            TextField(
                              controller: _footerCtrl,
                              maxLength: 160,
                              maxLines: 2,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                hintText: 'Terima kasih atas kunjungan Anda!',
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 14),

                            Text('Ukuran Kertas Preview',
                                style: AppTextStyles.captionMedium),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                for (final w in ['58mm', '80mm']) ...[
                                  if (w == '80mm') const SizedBox(width: 8),
                                  Expanded(
                                    child: TouchButton(
                                      label: w == '58mm'
                                          ? '58mm (Kompak)'
                                          : '80mm (Lebar)',
                                      variant: _paperWidth == w
                                          ? TouchButtonVariant.primary
                                          : TouchButtonVariant.outline,
                                      expanded: true,
                                      minHeight: 40,
                                      onPressed: () =>
                                          setState(() => _paperWidth = w),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 12),

                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('Tampilkan Logo di Bill',
                                  style: AppTextStyles.bodySemiBold),
                              subtitle: Text(
                                'Menampilkan logo toko di bagian atas struk.',
                                style: AppTextStyles.caption,
                              ),
                              value: _showLogo,
                              onChanged: (v) => setState(() => _showLogo = v),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text('Buka Bill Otomatis Setelah Bayar',
                                  style: AppTextStyles.bodySemiBold),
                              subtitle: Text(
                                'Langsung menampilkan Preview Bill setiap transaksi selesai.',
                                style: AppTextStyles.caption,
                              ),
                              value: _autoPreview,
                              onChanged: (v) =>
                                  setState(() => _autoPreview = v),
                            ),

                            if (_error != null) ...[
                              const SizedBox(height: 10),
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
                          ],
                        ),
                      ),
                    ),

                    Container(width: 1, color: AppColors.border),

                    // Right: Live Bill Preview
                    Expanded(
                      flex: 5,
                      child: Container(
                        margin: const EdgeInsets.only(left: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.bgCanvas,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            Text(
                              'LIVE PREVIEW BILL (${_paperWidth.toUpperCase()})',
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.textMuted,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Center(
                                  child: ReceiptBillView(
                                    brand: livePreviewBrand,
                                    invoiceNo: sampleInvoice,
                                    createdAt: DateTime.now(),
                                    cashierName: 'Kasir Demo',
                                    orderType: 'dine_in',
                                    paymentMethod: 'cash',
                                    items: const [
                                      ReceiptBillLine(
                                        itemName: 'Kopi Susu Gula Aren',
                                        unitPrice: 18000,
                                        qty: 2,
                                        lineTotal: 36000,
                                      ),
                                      ReceiptBillLine(
                                        itemName: 'Paket Hemat Pagi',
                                        unitPrice: 10000,
                                        qty: 1,
                                        lineTotal: 10000,
                                        isBundle: true,
                                      ),
                                    ],
                                    subtotal: 46000,
                                    discountAmount: 4600,
                                    totalAmount: 41400,
                                    cashReceived: 50000,
                                    changeAmount: 8600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    onPressed:
                        _busySave ? null : () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Simpan Template Bill',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.primary,
                    loading: _busySave,
                    onPressed: _save,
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
