import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/order_type_toggle.dart';
import '../../core/widgets/status_pill.dart';
import '../../core/widgets/touch_button.dart';
import '../../data/repositories/catalog_repository.dart';

final _allBundlesProvider = StreamProvider<List<BundleWithComponents>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchBundles();
});

final _productsForBundleProvider =
    StreamProvider<List<ProductWithCategory>>((ref) {
  return ref.watch(catalogRepositoryProvider).watchProducts();
});

class BundlingPage extends ConsumerWidget {
  const BundlingPage({super.key});

  Future<void> _openEditor(
    BuildContext context,
    List<ProductWithCategory> allProducts, {
    BundleWithComponents? existing,
  }) async {
    if (allProducts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tambahkan menu satuan terlebih dahulu.'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _BundleEditorDialog(
        allProducts: allProducts,
        existing: existing,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundles = ref.watch(_allBundlesProvider).value ?? const [];
    final products = ref.watch(_productsForBundleProvider).value ?? const [];

    return Padding(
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
                  Text('Menu Bundling', style: AppTextStyles.h1),
                  Text(
                    'Buat paket hemat dari kombinasi menu; stok paket otomatis mengikuti komponen.',
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
              TouchButton(
                label: 'Tambah Paket',
                icon: FontAwesomeIcons.plus,
                variant: TouchButtonVariant.accent,
                onPressed: () => _openEditor(context, products),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Expanded(
            child: bundles.isEmpty
                ? Center(
                    child: Text(
                      'Belum ada paket bundling.',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: bundles.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final item = bundles[index];
                      final normalDineIn =
                          item.normalPriceFor(OrderType.dineIn);
                      final saveDineIn = item.savingsFor(OrderType.dineIn);
                      final normalOnline =
                          item.normalPriceFor(OrderType.online);
                      final saveOnline = item.savingsFor(OrderType.online);
                      final stock = item.effectiveStock;

                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: item.bundle.isActive
                                ? AppColors.brandAccent.withValues(alpha: 0.35)
                                : AppColors.border,
                          ),
                        ),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 12,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 240,
                                maxWidth: 420,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const StatusPill(
                                        label: 'PAKET',
                                        tone: StatusTone.accent,
                                        icon: FontAwesomeIcons.layerGroup,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          item.bundle.name,
                                          style: AppTextStyles.h3,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    item.componentSummary,
                                    style: AppTextStyles.body.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  StatusPill(
                                    label: stock == 0
                                        ? 'Stok Efektif: Habis'
                                        : 'Stok Efektif: $stock paket',
                                    tone: stock == 0
                                        ? StatusTone.danger
                                        : stock <= 3
                                            ? StatusTone.warning
                                            : StatusTone.neutral,
                                    tabular: true,
                                  ),
                                ],
                              ),
                            ),

                            // Dual Pricing & Savings Comparison
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _PriceCompareBox(
                                  title: 'Dine In',
                                  bundlePrice: item.bundle.priceDineIn,
                                  normalPrice: normalDineIn,
                                  savings: saveDineIn,
                                  accentColor: AppColors.brandPrimary,
                                ),
                                const SizedBox(width: 12),
                                _PriceCompareBox(
                                  title: 'Online',
                                  bundlePrice: item.bundle.priceOnline,
                                  normalPrice: normalOnline,
                                  savings: saveOnline,
                                  accentColor: AppColors.online,
                                ),
                              ],
                            ),

                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Switch(
                                  value: item.bundle.isActive,
                                  onChanged: (val) async {
                                    await ref
                                        .read(catalogRepositoryProvider)
                                        .toggleBundleActive(
                                          item.bundle.id,
                                          val,
                                        );
                                  },
                                ),
                                const SizedBox(width: 8),
                                TouchButton(
                                  label: 'Edit',
                                  icon: FontAwesomeIcons.pen,
                                  variant: TouchButtonVariant.outline,
                                  minHeight: 40,
                                  onPressed: () => _openEditor(
                                    context,
                                    products,
                                    existing: item,
                                  ),
                                ),
                              ],
                            ),
                          ],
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

class _PriceCompareBox extends StatelessWidget {
  const _PriceCompareBox({
    required this.title,
    required this.bundlePrice,
    required this.normalPrice,
    required this.savings,
    required this.accentColor,
  });

  final String title;
  final int bundlePrice;
  final int normalPrice;
  final int savings;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceHover,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.label),
          const SizedBox(height: 2),
          Text(
            formatRupiah(bundlePrice),
            style: AppTextStyles.priceMedium.copyWith(color: accentColor),
          ),
          Text(
            'Normal ${formatRupiah(normalPrice)}',
            style: AppTextStyles.numericCaption.copyWith(
              decoration: TextDecoration.lineThrough,
              color: AppColors.textMuted,
              fontSize: 11,
            ),
          ),
          if (savings > 0) ...[
            const SizedBox(height: 4),
            StatusPill(
              label: 'Hemat ${formatRupiah(savings)}',
              tone: StatusTone.success,
              tabular: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _EditableComponent {
  _EditableComponent({required this.productId, required this.qty});
  int productId;
  int qty;
}

class _BundleEditorDialog extends ConsumerStatefulWidget {
  const _BundleEditorDialog({
    required this.allProducts,
    this.existing,
  });

  final List<ProductWithCategory> allProducts;
  final BundleWithComponents? existing;

  @override
  ConsumerState<_BundleEditorDialog> createState() =>
      _BundleEditorDialogState();
}

class _BundleEditorDialogState extends ConsumerState<_BundleEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _dineInCtrl;
  late final TextEditingController _onlineCtrl;
  late List<_EditableComponent> _components;
  late bool _isActive;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.bundle.name ?? '');
    _dineInCtrl = TextEditingController(
      text: e != null ? e.bundle.priceDineIn.toString() : '',
    );
    _onlineCtrl = TextEditingController(
      text: e != null ? e.bundle.priceOnline.toString() : '',
    );
    _isActive = e?.bundle.isActive ?? true;
    _components = e != null && e.components.isNotEmpty
        ? e.components
            .map(
              (c) => _EditableComponent(
                productId: c.product.id,
                qty: c.bundleItem.qty,
              ),
            )
            .toList()
        : [
            _EditableComponent(
              productId: widget.allProducts.first.product.id,
              qty: 1,
            ),
          ];
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dineInCtrl.dispose();
    _onlineCtrl.dispose();
    super.dispose();
  }

  int _calcNormal(OrderType type) {
    final map = {for (final p in widget.allProducts) p.product.id: p.product};
    var sum = 0;
    for (final c in _components) {
      final prod = map[c.productId];
      if (prod != null) {
        sum += (type == OrderType.online ? prod.priceOnline : prod.priceDineIn) *
            c.qty;
      }
    }
    return sum;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final repo = ref.read(catalogRepositoryProvider);
      final dineIn = parseRupiahInput(_dineInCtrl.text);
      final online = parseRupiahInput(_onlineCtrl.text);
      final inputs = _components
          .map((c) => BundleComponentInput(productId: c.productId, qty: c.qty))
          .toList();

      if (widget.existing == null) {
        await repo.createBundle(
          name: _nameCtrl.text,
          priceDineIn: dineIn,
          priceOnline: online,
          components: inputs,
          isActive: _isActive,
        );
      } else {
        await repo.updateBundle(
          id: widget.existing!.bundle.id,
          name: _nameCtrl.text,
          priceDineIn: dineIn,
          priceOnline: online,
          components: inputs,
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
    final normalDineIn = _calcNormal(OrderType.dineIn);
    final normalOnline = _calcNormal(OrderType.online);
    final inputDineIn = parseRupiahInput(_dineInCtrl.text);
    final inputOnline = parseRupiahInput(_onlineCtrl.text);
    final saveDineIn = normalDineIn - inputDineIn;
    final saveOnline = normalOnline - inputOnline;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.existing == null
                          ? 'Tambah Paket Bundling'
                          : 'Edit Paket Bundling',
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
            const Divider(height: 1),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Nama Paket', style: AppTextStyles.captionMedium),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: Paket Hemat Pagi',
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Komponen Menu',
                          style: AppTextStyles.bodySemiBold,
                        ),
                        TouchButton(
                          label: 'Tambah Komponen',
                          icon: FontAwesomeIcons.plus,
                          variant: TouchButtonVariant.outline,
                          minHeight: 36,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          onPressed: () {
                            setState(() {
                              _components.add(
                                _EditableComponent(
                                  productId:
                                      widget.allProducts.first.product.id,
                                  qty: 1,
                                ),
                              );
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    for (var i = 0; i < _components.length; i++) ...[
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: _components[i].productId,
                              items: [
                                for (final p in widget.allProducts)
                                  DropdownMenuItem(
                                    value: p.product.id,
                                    child: Text(
                                      '${p.product.name} (${formatRupiah(p.product.priceDineIn)})',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (val) {
                                if (val != null) {
                                  setState(
                                    () => _components[i].productId = val,
                                  );
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const FaIcon(
                                    FontAwesomeIcons.minus,
                                    size: 12,
                                  ),
                                  onPressed: _components[i].qty > 1
                                      ? () => setState(
                                            () => _components[i].qty--,
                                          )
                                      : null,
                                ),
                                Text(
                                  '${_components[i].qty}',
                                  style: AppTextStyles.numericBody.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                IconButton(
                                  icon: const FaIcon(
                                    FontAwesomeIcons.plus,
                                    size: 12,
                                  ),
                                  onPressed: () =>
                                      setState(() => _components[i].qty++),
                                ),
                              ],
                            ),
                          ),
                          if (_components.length > 1)
                            IconButton(
                              icon: const FaIcon(
                                FontAwesomeIcons.trash,
                                size: 14,
                                color: AppColors.danger,
                              ),
                              onPressed: () =>
                                  setState(() => _components.removeAt(i)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    const SizedBox(height: 12),

                    // Auto-calculated normal prices & savings
                    Container(
                      padding: const EdgeInsets.all(14),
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
                                  'Normal Dine In: ${formatRupiah(normalDineIn)}',
                                  style: AppTextStyles.numericCaption,
                                ),
                                if (inputDineIn > 0 && saveDineIn > 0)
                                  Text(
                                    'Hemat ${formatRupiah(saveDineIn)}',
                                    style: AppTextStyles.captionMedium.copyWith(
                                      color: AppColors.success,
                                      fontFeatures: AppTextStyles.tabular,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Normal Online: ${formatRupiah(normalOnline)}',
                                  style: AppTextStyles.numericCaption,
                                ),
                                if (inputOnline > 0 && saveOnline > 0)
                                  Text(
                                    'Hemat ${formatRupiah(saveOnline)}',
                                    style: AppTextStyles.captionMedium.copyWith(
                                      color: AppColors.success,
                                      fontFeatures: AppTextStyles.tabular,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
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
                                'Harga Paket Dine In (Rp)',
                                style: AppTextStyles.captionMedium,
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _dineInCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                style: AppTextStyles.numericBody,
                                decoration:
                                    const InputDecoration(hintText: '10000'),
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
                                'Harga Paket Online (Rp)',
                                style: AppTextStyles.captionMedium.copyWith(
                                  color: AppColors.online,
                                ),
                              ),
                              const SizedBox(height: 6),
                              TextField(
                                controller: _onlineCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                style: AppTextStyles.numericBody,
                                decoration:
                                    const InputDecoration(hintText: '13000'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Paket Aktif', style: AppTextStyles.bodySemiBold),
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
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TouchButton(
                    label: 'Batal',
                    variant: TouchButtonVariant.outline,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  TouchButton(
                    label: 'Simpan Paket',
                    icon: FontAwesomeIcons.check,
                    variant: TouchButtonVariant.accent,
                    loading: _saving,
                    onPressed: _save,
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
