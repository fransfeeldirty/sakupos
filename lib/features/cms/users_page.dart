import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/apk_installer.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/issue_reporter.dart';
import '../../core/utils/platform_file.dart';
import '../../core/utils/update_checker.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../core/widgets/update_banner.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/backup_repository.dart';
import '../auth/auth_controller.dart';
import '../pos/pos_controller.dart';

final _allUsersProvider = StreamProvider<List<User>>((ref) {
  return ref.watch(authRepositoryProvider).watchAllUsers();
});

final _appSettingsProvider = StreamProvider<Map<String, String>>((ref) {
  return ref.watch(backupRepositoryProvider).watchSettings();
});

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
  final _storeNameCtrl = TextEditingController();
  final _taglineCtrl = TextEditingController();
  final _invoicePrefixCtrl = TextEditingController();
  final _nmidCtrl = TextEditingController();
  bool _settingsLoaded = false;
  bool _busyBrand = false;
  bool _busyLogo = false;
  bool _busyBackup = false;
  bool _busyRestore = false;
  bool _busyQris = false;

  @override
  void dispose() {
    _storeNameCtrl.dispose();
    _taglineCtrl.dispose();
    _invoicePrefixCtrl.dispose();
    _nmidCtrl.dispose();
    super.dispose();
  }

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

  Future<void> _openUserEditor({User? existing}) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UserEditorDialog(existing: existing),
    );
  }

  Future<void> _toggleUserActive(User user, bool nextActive) async {
    try {
      await ref
          .read(authRepositoryProvider)
          .toggleUserActive(user.id, nextActive);
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    }
  }

  Future<void> _saveBrandIdentity() async {
    if (_busyBrand) return;
    setState(() => _busyBrand = true);
    try {
      await ref.read(backupRepositoryProvider).saveBrandIdentity(
            storeName: _storeNameCtrl.text,
            storeTagline: _taglineCtrl.text,
            invoicePrefix: _invoicePrefixCtrl.text,
          );
      final updated =
          await ref.read(backupRepositoryProvider).getBrandSettings();
      if (mounted) {
        _storeNameCtrl.text = updated.storeName;
        _taglineCtrl.text = updated.storeTagline;
        _invoicePrefixCtrl.text = updated.invoicePrefix;
      }
      _showSnack(
        'Identitas aplikasi "${updated.storeName}" berhasil disimpan.',
      );
    } catch (e) {
      _showSnack(e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _busyBrand = false);
    }
  }

  Future<void> _uploadBrandLogo() async {
    if (_busyLogo) return;
    setState(() => _busyLogo = true);
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        setState(() => _busyLogo = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        _showSnack('Gagal membaca file logo.', isError: true);
        return;
      }
      await ref.read(backupRepositoryProvider).saveBrandLogoBytes(
            bytes: bytes,
            fileName: picked.name,
          );
      _showSnack('Logo custom berhasil disimpan secara offline.');
    } catch (e) {
      _showSnack('Gagal mengunggah logo: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyLogo = false);
    }
  }

  Future<void> _removeBrandLogo() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus Logo Custom?',
      message:
          'Logo akan kembali ke monogram nama brand (atau logo default jika menggunakan nama default).',
      confirmLabel: 'Reset Logo',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(backupRepositoryProvider).clearBrandLogo();
    _showSnack('Logo custom dihapus.');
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

  Future<void> _saveQrisNmid() async {
    final repo = ref.read(backupRepositoryProvider);
    await repo.setSetting('qris_nmid', _nmidCtrl.text.trim());
    _showSnack('NMID QRIS berhasil disimpan.');
  }

  Future<void> _uploadQrisImage() async {
    if (_busyQris) return;
    setState(() => _busyQris = true);
    try {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null) {
        setState(() => _busyQris = false);
        return;
      }
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) {
        _showSnack('Gagal membaca file gambar QRIS.', isError: true);
        return;
      }
      await ref.read(backupRepositoryProvider).saveQrisImageBytes(
            bytes: bytes,
            fileName: picked.name,
          );
      _showSnack('Gambar QRIS merchant berhasil disimpan secara offline.');
    } catch (e) {
      _showSnack('Gagal mengunggah QRIS: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busyQris = false);
    }
  }

  Future<void> _removeQrisImage() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus Gambar QRIS?',
      message: 'Modal QRIS akan kembali menampilkan placeholder bawaan.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(backupRepositoryProvider).clearQrisImage();
    _showSnack('Gambar QRIS dihapus.');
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

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(_allUsersProvider).value ?? const [];
    final settings = ref.watch(_appSettingsProvider).value ?? const {};
    final brand = BrandSettings.fromMap(settings);

    if (!_settingsLoaded && settings.isNotEmpty) {
      _settingsLoaded = true;
      _storeNameCtrl.text = brand.storeName;
      _taglineCtrl.text = brand.storeTagline;
      _invoicePrefixCtrl.text = brand.invoicePrefix;
      _nmidCtrl.text = brand.qrisNmid;
    }

    final qrisPath = brand.qrisImagePath;
    final hasQrisFile = hasValidQrisImage(qrisPath);
    final previewPrefix = _invoicePrefixCtrl.text
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final invoicePreview =
        '${previewPrefix.isEmpty ? kDefaultInvoicePrefix : previewPrefix}-${toCompactDate(DateTime.now())}-001';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section 1: User & PIN (FR-CMS-06)
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('User & PIN', style: AppTextStyles.h1),
                  Text(
                    'Kelola akun kasir (Staff) dan System Administrator. Setiap akun aktif wajib memiliki PIN 6 digit unik.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              TouchButton(
                label: 'Tambah User',
                icon: FontAwesomeIcons.plus,
                variant: TouchButtonVariant.accent,
                onPressed: () => _openUserEditor(),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: constraints.maxWidth,
                    ),
                    child: DataTable(
                      columnSpacing: 28,
                      horizontalMargin: 20,
                  headingRowColor: const WidgetStatePropertyAll(
                    AppColors.surfaceHover,
                  ),
                  columns: const [
                    DataColumn(label: Text('Nama Lengkap')),
                    DataColumn(label: Text('Role')),
                    DataColumn(label: Text('PIN')),
                    DataColumn(label: Text('Status Aktif')),
                    DataColumn(label: Text('Aksi')),
                  ],
                  rows: [
                    for (final u in users)
                      DataRow(
                        cells: [
                          DataCell(
                            Text(u.name, style: AppTextStyles.bodySemiBold),
                          ),
                          DataCell(
                            StatusPill(
                              label: u.role == 'admin'
                                  ? 'System Admin'
                                  : 'Staff',
                              tone: u.role == 'admin'
                                  ? StatusTone.accent
                                  : StatusTone.neutral,
                            ),
                          ),
                          DataCell(
                            Text(
                              '••••••',
                              style: AppTextStyles.bodySemiBold.copyWith(
                                letterSpacing: 3,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          DataCell(
                            Switch(
                              value: u.isActive,
                              onChanged: (v) => _toggleUserActive(u, v),
                            ),
                          ),
                          DataCell(
                            TouchButton(
                              label: 'Edit / Reset PIN',
                              icon: FontAwesomeIcons.pen,
                              variant: TouchButtonVariant.outline,
                              minHeight: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              onPressed: () => _openUserEditor(existing: u),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
              },
            ),
          ),

          const SizedBox(height: 28),

          // Section 2: Identitas & Branding Aplikasi (Multi-Brand / White-Label)
          Text('Identitas & Branding Aplikasi', style: AppTextStyles.h1),
          const SizedBox(height: 4),
          Text(
            'Sesuaikan logo, nama usaha, tagline, dan prefix nomor nota agar aplikasi cocok untuk brand Anda.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 680;
                final logoBox = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Preview Logo', style: AppTextStyles.captionMedium),
                    const SizedBox(height: 8),
                    Container(
                      width: narrow ? double.infinity : 200,
                      height: 112,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHover,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      alignment: Alignment.center,
                      child: brand.hasCustomLogo
                          ? buildLocalImageWidget(
                              brand.logoPath,
                              width: 176,
                              height: 88,
                              fit: BoxFit.contain,
                            )
                          : brand.usesDefaultSeporsiLogo
                              ? Image.asset(
                                  'assets/images/sakupos_icon.png',
                                  height: 76,
                                  fit: BoxFit.contain,
                                )
                              : Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    color: AppColors.brandPrimary,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    brand.monogram,
                                    style: AppTextStyles.h1.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TouchButton(
                          label: 'Unggah Logo',
                          icon: FontAwesomeIcons.pen,
                          variant: TouchButtonVariant.outline,
                          minHeight: 40,
                          loading: _busyLogo,
                          onPressed: _uploadBrandLogo,
                        ),
                        if (brand.hasCustomLogo)
                          TouchButton(
                            label: 'Reset',
                            icon: FontAwesomeIcons.trash,
                            variant: TouchButtonVariant.subtle,
                            minHeight: 40,
                            onPressed: _removeBrandLogo,
                          ),
                      ],
                    ),
                  ],
                );

                final fieldsBox = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Nama Aplikasi / Toko',
                                style: AppTextStyles.captionMedium,
                              ),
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
                              Text(
                                'Prefix Nomor Nota',
                                style: AppTextStyles.captionMedium,
                              ),
                              const SizedBox(height: 4),
                              TextField(
                                controller: _invoicePrefixCtrl,
                                maxLength: 6,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[a-zA-Z0-9]'),
                                  ),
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
                    Text(
                      'Tagline / Subjudul',
                      style: AppTextStyles.captionMedium,
                    ),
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
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        TouchButton(
                          label: 'Simpan Pengaturan Brand',
                          icon: FontAwesomeIcons.check,
                          variant: TouchButtonVariant.primary,
                          loading: _busyBrand,
                          onPressed: _saveBrandIdentity,
                        ),
                        if (supportsHomeShortcut)
                          TouchButton(
                            label: 'Shortcut Beranda',
                            icon: FontAwesomeIcons.plus,
                            variant: TouchButtonVariant.outline,
                            onPressed: () => _pinHomeShortcut(brand),
                          ),
                      ],
                    ),
                  ],
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      logoBox,
                      const SizedBox(height: 16),
                      fieldsBox,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    logoBox,
                    const SizedBox(width: 22),
                    Expanded(child: fieldsBox),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 28),

          // Section 3: Pengaturan QRIS & Backup Lokal (FR-CMS-07)
          Text('Pengaturan QRIS & Backup Lokal', style: AppTextStyles.h1),
          const SizedBox(height: 4),
          Text(
            'Simpan gambar QRIS statis toko di perangkat dan cadangkan database SQLite lokal.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 760;
              final qrisCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.qrcode,
                          size: 16,
                          color: AppColors.info,
                        ),
                        const SizedBox(width: 8),
                        Text('QRIS Merchant Offline', style: AppTextStyles.h3),
                      ],
                    ),
                    const SizedBox(height: 14),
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
                            qrisPath,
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
                              Text(
                                'NMID QRIS (Opsional)',
                                style: AppTextStyles.captionMedium,
                              ),
                              const SizedBox(height: 4),
                              TextField(
                                controller: _nmidCtrl,
                                decoration: const InputDecoration(
                                  hintText: 'ID102003004005',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TouchButton(
                          label: 'Simpan NMID',
                          icon: FontAwesomeIcons.check,
                          variant: TouchButtonVariant.primary,
                          onPressed: _saveQrisNmid,
                        ),
                        TouchButton(
                          label: 'Unggah Gambar QRIS',
                          icon: FontAwesomeIcons.qrcode,
                          variant: TouchButtonVariant.outline,
                          loading: _busyQris,
                          onPressed: _uploadQrisImage,
                        ),
                        if (hasQrisFile)
                          TouchButton(
                            label: 'Hapus QR',
                            icon: FontAwesomeIcons.trash,
                            variant: TouchButtonVariant.subtle,
                            onPressed: _removeQrisImage,
                          ),
                      ],
                    ),
                  ],
                ),
              );

              final backupCard = Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const FaIcon(
                          FontAwesomeIcons.sliders,
                          size: 16,
                          color: AppColors.brandAccent,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Backup & Restore Database (.sqlite)',
                          style: AppTextStyles.h3,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Karena aplikasi berjalan 100% offline, lakukan backup berkala untuk mengamankan data menu, transaksi, dan laporan keuangan.',
                      style: AppTextStyles.caption,
                    ),
                    const SizedBox(height: 18),
                    TouchButton(
                      label: 'Backup Database (.sqlite)',
                      icon: FontAwesomeIcons.check,
                      variant: TouchButtonVariant.accent,
                      expanded: true,
                      loading: _busyBackup,
                      onPressed: _backupDatabase,
                    ),
                    const SizedBox(height: 10),
                    TouchButton(
                      label: 'Restore dari File Backup (.sqlite)',
                      icon: FontAwesomeIcons.arrowLeft,
                      variant: TouchButtonVariant.outline,
                      expanded: true,
                      loading: _busyRestore,
                      onPressed: _restoreDatabase,
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Builder(
                      builder: (context) {
                        final updateState = ref.watch(updateControllerProvider);
                        return Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Versi Aplikasi v${updateState.currentVersion}',
                                    style: AppTextStyles.bodySemiBold,
                                  ),
                                  Text(
                                    updateState.availableUpdate != null
                                        ? 'Versi baru v${updateState.availableUpdate!.latestVersion} tersedia!'
                                        : 'Cek rilis terbaru dari GitHub (opsional saat online)',
                                    style: AppTextStyles.caption.copyWith(
                                      color: updateState.availableUpdate != null
                                          ? AppColors.info
                                          : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TouchButton(
                              label: updateState.availableUpdate != null
                                  ? 'Update'
                                  : 'Cek Update',
                              variant: updateState.availableUpdate != null
                                  ? TouchButtonVariant.info
                                  : TouchButtonVariant.subtle,
                              minHeight: 40,
                              loading: updateState.isChecking,
                              onPressed: () async {
                                final info = await ref
                                    .read(updateControllerProvider.notifier)
                                    .checkForUpdates(resetDismiss: true);
                                if (!context.mounted) return;
                                if (info != null) {
                                  await showAppUpdateDialog(context, info);
                                } else {
                                  _showSnack(
                                    'Aplikasi sudah menggunakan versi terbaru (v${ref.read(updateControllerProvider).currentVersion}) atau perangkat sedang offline.',
                                  );
                                }
                              },
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Builder(
                      builder: (context) {
                        final updateState = ref.watch(updateControllerProvider);
                        final size = MediaQuery.sizeOf(context);
                        final screenLabel =
                            '${size.width.round()}x${size.height.round()}';
                        final errCount = AppErrorLog.count;
                        return Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            TouchButton(
                              label: errCount > 0
                                  ? 'Laporkan Bug ($errCount log)'
                                  : 'Laporkan Bug',
                              icon: FontAwesomeIcons.triangleExclamation,
                              variant: TouchButtonVariant.outline,
                              minHeight: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              onPressed: () async {
                                final ok = await openGithubIssueReport(
                                  appVersion: updateState.currentVersion,
                                  screenSize: screenLabel,
                                );
                                if (!ok && context.mounted) {
                                  _showSnack(
                                    'Tidak dapat membuka GitHub Issues (pastikan perangkat terhubung internet).',
                                    isError: true,
                                  );
                                }
                              },
                            ),
                            TouchButton(
                              label: 'Usulkan Fitur',
                              icon: FontAwesomeIcons.lightbulb,
                              variant: TouchButtonVariant.subtle,
                              minHeight: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              onPressed: () async {
                                final ok = await openGithubIssueReport(
                                  appVersion: updateState.currentVersion,
                                  screenSize: screenLabel,
                                  isFeatureRequest: true,
                                );
                                if (!ok && context.mounted) {
                                  _showSnack(
                                    'Tidak dapat membuka GitHub Issues (pastikan perangkat terhubung internet).',
                                    isError: true,
                                  );
                                }
                              },
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              );

              if (stacked) {
                return Column(
                  children: [
                    qrisCard,
                    const SizedBox(height: 14),
                    backupCard,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: qrisCard),
                  const SizedBox(width: 16),
                  Expanded(flex: 4, child: backupCard),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _UserEditorDialog extends ConsumerStatefulWidget {
  const _UserEditorDialog({this.existing});

  final User? existing;

  @override
  ConsumerState<_UserEditorDialog> createState() => _UserEditorDialogState();
}

class _UserEditorDialogState extends ConsumerState<_UserEditorDialog> {
  late final TextEditingController _nameCtrl;
  final TextEditingController _pinCtrl = TextEditingController();
  late String _role;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _role = e?.role ?? 'staff';
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(authRepositoryProvider);
      if (widget.existing == null) {
        await repo.createUser(
          name: _nameCtrl.text,
          role: _role,
          pin: _pinCtrl.text.trim(),
          isActive: _isActive,
        );
      } else {
        await repo.updateUser(
          id: widget.existing!.id,
          name: _nameCtrl.text,
          role: _role,
          newPin: _pinCtrl.text.trim().isEmpty ? null : _pinCtrl.text.trim(),
          isActive: _isActive,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEdit ? 'Edit User & Reset PIN' : 'Tambah User Baru',
                style: AppTextStyles.h2,
              ),
              const SizedBox(height: 16),
              Text('Nama Lengkap', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(hintText: 'Contoh: Budi'),
              ),
              const SizedBox(height: 14),
              Text('Role Hak Akses', style: AppTextStyles.captionMedium),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: 'Staff (Kasir)',
                      variant: _role == 'staff'
                          ? TouchButtonVariant.primary
                          : TouchButtonVariant.outline,
                      expanded: true,
                      onPressed: () => setState(() => _role = 'staff'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TouchButton(
                      label: 'System Admin',
                      variant: _role == 'admin'
                          ? TouchButtonVariant.accent
                          : TouchButtonVariant.outline,
                      expanded: true,
                      onPressed: () => setState(() => _role = 'admin'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                isEdit
                    ? 'PIN Baru (6 Digit — kosongkan jika tidak diubah)'
                    : 'PIN 6 Digit',
                style: AppTextStyles.captionMedium,
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _pinCtrl,
                obscureText: true,
                maxLength: 6,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTextStyles.numericBody.copyWith(letterSpacing: 4),
                decoration: const InputDecoration(
                  hintText: '••••••',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Akun Aktif', style: AppTextStyles.bodySemiBold),
                  Switch(
                    value: _isActive,
                    onChanged: (v) => setState(() => _isActive = v),
                  ),
                ],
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
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Simpan',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.accent,
                    loading: _saving,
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
