import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/auth_repository.dart';

final _allUsersProvider = StreamProvider<List<User>>((ref) {
  return ref.watch(authRepositoryProvider).watchAllUsers();
});

class UsersPage extends ConsumerStatefulWidget {
  const UsersPage({super.key});

  @override
  ConsumerState<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends ConsumerState<UsersPage> {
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

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(_allUsersProvider).value ?? const [];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                  const SizedBox(height: 2),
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
                    ? 'PIN Baru (6 Digit - kosongkan jika tidak diubah)'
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
