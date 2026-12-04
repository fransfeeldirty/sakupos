import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/catalog_repository.dart';

final _allCategoriesProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchCategories();
});

final _allProductsProvider = StreamProvider<List<ProductWithCategory>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchProducts();
});

class MenuPage extends ConsumerStatefulWidget {
  const MenuPage({super.key});

  @override
  ConsumerState<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends ConsumerState<MenuPage> {
  int? _selectedCategoryId;
  String _search = '';

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? AppColors.danger : AppColors.success,
        ),
      );
  }

  Future<void> _openProductDrawer(
    List<Category> categories, {
    Product? existing,
  }) async {
    if (categories.isEmpty) {
      _showSnack('Buat minimal satu kategori terlebih dahulu.', isError: true);
      return;
    }
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Form Menu',
      barrierColor: Colors.black45,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (ctx, _, _) {
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: AppColors.surface,
            child: SizedBox(
              width: MediaQuery.sizeOf(ctx).width < 520
                  ? MediaQuery.sizeOf(ctx).width
                  : 460,
              height: double.infinity,
              child: _ProductFormDrawer(
                categories: categories,
                existing: existing,
                onSaved: (msg) => _showSnack(msg),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openCategoryManager() async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _CategoryManagerDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(_allCategoriesProvider).value ?? const [];
    final products = ref.watch(_allProductsProvider).value ?? const [];

    final q = _search.trim().toLowerCase();
    final filtered = products.where((p) {
      if (_selectedCategoryId != null &&
          p.product.categoryId != _selectedCategoryId) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.product.name.toLowerCase().contains(q) ||
          p.product.description.toLowerCase().contains(q) ||
          p.categoryName.toLowerCase().contains(q);
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Kategori & Menu', style: AppTextStyles.h1),
                  Text(
                    'Kelola produk, stok harian, dan tarif Dual Pricing (Dine In & Online)',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TouchButton(
                    label: 'Kelola Kategori',
                    icon: FontAwesomeIcons.sliders,
                    variant: TouchButtonVariant.outline,
                    onPressed: _openCategoryManager,
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Tambah Menu',
                    icon: FontAwesomeIcons.plus,
                    variant: TouchButtonVariant.accent,
                    onPressed: () => _openProductDrawer(categories),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Filter bar
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 280,
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama menu...',
                    fillColor: AppColors.surface,
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(left: 12, right: 8),
                      child: FaIcon(
                        FontAwesomeIcons.magnifyingGlass,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                    ),
                    prefixIconConstraints: BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
                ),
              ),
              _FilterChipButton(
                label: 'Semua (${products.length})',
                selected: _selectedCategoryId == null,
                onTap: () => setState(() => _selectedCategoryId = null),
              ),
              for (final c in categories)
                _FilterChipButton(
                  label: c.isActive ? c.name : '${c.name} (Nonaktif)',
                  selected: _selectedCategoryId == c.id,
                  onTap: () => setState(() => _selectedCategoryId = c.id),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // Product Dual Pricing Table
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: filtered.isEmpty
                  ? Center(
                      child: Text(
                        'Belum ada menu pada filter ini.',
                        style: AppTextStyles.body.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          child: SingleChildScrollView(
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
                            dataRowMinHeight: 58,
                            dataRowMaxHeight: 68,
                            columns: const [
                              DataColumn(label: Text('Menu')),
                              DataColumn(label: Text('Kategori')),
                              DataColumn(label: Text('Stok'), numeric: true),
                              DataColumn(
                                label: Text('Harga Dine In'),
                                numeric: true,
                              ),
                              DataColumn(
                                label: Text('Harga Online'),
                                numeric: true,
                              ),
                              DataColumn(label: Text('Aktif')),
                              DataColumn(label: Text('Aksi')),
                            ],
                            rows: [
                              for (final item in filtered)
                                DataRow(
                                  cells: [
                                    DataCell(
                                      SizedBox(
                                        width: 230,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.product.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.bodySemiBold,
                                            ),
                                            if (item.product.description
                                                .isNotEmpty)
                                              Text(
                                                item.product.description,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTextStyles.caption,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      StatusPill(label: item.categoryName),
                                    ),
                                    DataCell(
                                      StatusPill(
                                        label: item.product.stock == 0
                                            ? 'Habis (0)'
                                            : '${item.product.stock}',
                                        tone: item.product.stock == 0
                                            ? StatusTone.danger
                                            : item.product.stock <= 3
                                                ? StatusTone.warning
                                                : StatusTone.neutral,
                                        tabular: true,
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatRupiah(item.product.priceDineIn),
                                        style: AppTextStyles.priceSmall.copyWith(
                                          color: AppColors.brandPrimary,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        formatRupiah(item.product.priceOnline),
                                        style: AppTextStyles.priceSmall.copyWith(
                                          color: AppColors.online,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Switch(
                                        value: item.product.isActive,
                                        onChanged: (val) async {
                                          await ref
                                              .read(catalogRepositoryProvider)
                                              .toggleProductActive(
                                                item.product.id,
                                                val,
                                              );
                                        },
                                      ),
                                    ),
                                    DataCell(
                                      TouchButton(
                                        label: 'Edit',
                                        icon: FontAwesomeIcons.pen,
                                        variant: TouchButtonVariant.outline,
                                        minHeight: 38,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        onPressed: () => _openProductDrawer(
                                          categories,
                                          existing: item.product,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductFormDrawer extends ConsumerStatefulWidget {
  const _ProductFormDrawer({
    required this.categories,
    this.existing,
    required this.onSaved,
  });

  final List<Category> categories;
  final Product? existing;
  final ValueChanged<String> onSaved;

  @override
  ConsumerState<_ProductFormDrawer> createState() => _ProductFormDrawerState();
}

class _ProductFormDrawerState extends ConsumerState<_ProductFormDrawer> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _dineInCtrl;
  late final TextEditingController _onlineCtrl;
  late int _categoryId;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _stockCtrl = TextEditingController(text: (e?.stock ?? 0).toString());
    _dineInCtrl =
        TextEditingController(text: e != null ? e.priceDineIn.toString() : '');
    _onlineCtrl =
        TextEditingController(text: e != null ? e.priceOnline.toString() : '');
    _categoryId = e?.categoryId ?? widget.categories.first.id;
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _stockCtrl.dispose();
    _dineInCtrl.dispose();
    _onlineCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final repo = ref.read(catalogRepositoryProvider);
      final dineIn = parseRupiahInput(_dineInCtrl.text);
      final online = parseRupiahInput(_onlineCtrl.text);
      final stock = parseRupiahInput(_stockCtrl.text);

      if (widget.existing == null) {
        await repo.createProduct(
          categoryId: _categoryId,
          name: _nameCtrl.text,
          description: _descCtrl.text,
          priceDineIn: dineIn,
          priceOnline: online,
          stock: stock,
          isActive: _isActive,
        );
        widget.onSaved('Menu "${_nameCtrl.text.trim()}" berhasil ditambahkan.');
      } else {
        await repo.updateProduct(
          id: widget.existing!.id,
          categoryId: _categoryId,
          name: _nameCtrl.text,
          description: _descCtrl.text,
          priceDineIn: dineIn,
          priceOnline: online,
          stock: stock,
          isActive: _isActive,
        );
        widget.onSaved('Menu "${_nameCtrl.text.trim()}" berhasil diperbarui.');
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

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(22, 18, 14, 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isEdit ? 'Edit Menu' : 'Tambah Menu Baru',
                    style: AppTextStyles.h2,
                  ),
                ),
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
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Nama Menu', style: AppTextStyles.captionMedium),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Kopi Susu Seporsi',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama menu wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Text('Kategori', style: AppTextStyles.captionMedium),
                    const SizedBox(height: 6),
                    DropdownButtonFormField<int>(
                      initialValue: _categoryId,
                      items: [
                        for (final c in widget.categories)
                          DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _categoryId = val);
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Deskripsi Singkat (Opsional)',
                      style: AppTextStyles.captionMedium,
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Keterangan rasa atau ukuran porsi',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Harga Dine In (Rp)',
                                style: AppTextStyles.captionMedium,
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _dineInCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTextStyles.numericBody,
                                decoration: const InputDecoration(
                                  hintText: '12000',
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? 'Wajib diisi'
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Harga Online (Rp)',
                                style: AppTextStyles.captionMedium.copyWith(
                                  color: AppColors.online,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextFormField(
                                controller: _onlineCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                style: AppTextStyles.numericBody,
                                decoration: const InputDecoration(
                                  hintText: '15000',
                                ),
                                validator: (v) => (v == null || v.isEmpty)
                                    ? 'Wajib diisi'
                                    : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('Stok Tersedia', style: AppTextStyles.captionMedium),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _stockCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: AppTextStyles.numericBody,
                      decoration: const InputDecoration(hintText: '0'),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'Stok wajib diisi' : null,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceHover,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Status Aktif',
                                  style: AppTextStyles.bodySemiBold,
                                ),
                                Text(
                                  'Tampilkan menu ini di layar kasir',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: _isActive,
                            onChanged: (v) => setState(() => _isActive = v),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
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
          ),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    expanded: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: TouchButton(
                    label: isEdit ? 'Simpan Perubahan' : 'Simpan Menu',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.accent,
                    expanded: true,
                    loading: _saving,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryManagerDialog extends ConsumerStatefulWidget {
  const _CategoryManagerDialog();

  @override
  ConsumerState<_CategoryManagerDialog> createState() =>
      _CategoryManagerDialogState();
}

class _CategoryManagerDialogState
    extends ConsumerState<_CategoryManagerDialog> {
  final _newNameCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _newNameCtrl.dispose();
    super.dispose();
  }

  Future<void> _addCategory() async {
    setState(() => _error = null);
    try {
      await ref
          .read(catalogRepositoryProvider)
          .createCategory(_newNameCtrl.text);
      _newNameCtrl.clear();
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  Future<void> _renameCategory(Category cat) async {
    final ctrl = TextEditingController(text: cat.name);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ubah Nama Kategori', style: AppTextStyles.h2),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'Nama kategori'),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TouchButton(
                      label: 'Batal',
                      variant: TouchButtonVariant.outline,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                    const SizedBox(width: 8),
                    TouchButton(
                      label: 'Simpan',
                      variant: TouchButtonVariant.accent,
                      onPressed: () => Navigator.of(ctx).pop(ctrl.text),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    ctrl.dispose();
    if (saved == null) return;
    try {
      await ref.read(catalogRepositoryProvider).updateCategory(
            id: cat.id,
            name: saved,
            isActive: cat.isActive,
          );
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  Future<void> _deleteCategory(Category cat) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hapus Kategori "${cat.name}"?',
      message:
          'Kategori hanya dapat dihapus permanen jika sudah tidak memiliki produk.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(catalogRepositoryProvider).deleteCategory(cat.id);
      if (mounted) setState(() => _error = null);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(_allCategoriesProvider).value ?? const [];

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Kelola Kategori', style: AppTextStyles.h2),
                  ),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newNameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Tambah kategori baru (mis. Snack)...',
                      ),
                      onSubmitted: (_) => _addCategory(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TouchButton(
                    label: 'Tambah',
                    icon: FontAwesomeIcons.plus,
                    variant: TouchButtonVariant.accent,
                    onPressed: _addCategory,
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
              const SizedBox(height: 14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, idx) {
                    final cat = categories[idx];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      title: Text(cat.name, style: AppTextStyles.bodySemiBold),
                      subtitle: Text(
                        cat.isActive ? 'Aktif di Kasir' : 'Nonaktif',
                        style: AppTextStyles.caption,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: cat.isActive,
                            onChanged: (val) async {
                              await ref
                                  .read(catalogRepositoryProvider)
                                  .updateCategory(
                                    id: cat.id,
                                    name: cat.name,
                                    isActive: val,
                                  );
                            },
                          ),
                          IconButton(
                            tooltip: 'Ubah nama',
                            icon: const FaIcon(
                              FontAwesomeIcons.pen,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            onPressed: () => _renameCategory(cat),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            icon: const FaIcon(
                              FontAwesomeIcons.trash,
                              size: 14,
                              color: AppColors.danger,
                            ),
                            onPressed: () => _deleteCategory(cat),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.captionMedium.copyWith(
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
