import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/order_type_toggle.dart';
import '../../../data/repositories/catalog_repository.dart';
import '../pos_controller.dart';
import 'product_card.dart';

const int kCatalogPageSize = 6;

class CatalogPanel extends ConsumerStatefulWidget {
  const CatalogPanel({super.key});

  @override
  ConsumerState<CatalogPanel> createState() => _CatalogPanelState();
}

class _CatalogPanelState extends ConsumerState<CatalogPanel> {
  final TextEditingController _searchController = TextEditingController();
  int _currentPage = 0;

  @override
  void dispose() {
    _searchController.dispose();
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

  void _goToPage(int page) {
    if (_currentPage == page) return;
    setState(() => _currentPage = page);
  }

  @override
  Widget build(BuildContext context) {
    final posState = ref.watch(posControllerProvider);
    final categoriesAsync = ref.watch(activeCategoriesProvider);
    final productsAsync = ref.watch(activeProductsProvider);
    final bundlesAsync = ref.watch(activeBundlesProvider);

    final products = productsAsync.value ?? const <ProductWithCategory>[];
    final bundles = bundlesAsync.value ?? const <BundleWithComponents>[];
    final categories = categoriesAsync.value ?? const [];

    final liveStockMap = {
      for (final p in products) p.product.id: p.product.stock,
    };

    final query = posState.searchQuery.trim().toLowerCase();
    final selectedCat = posState.selectedCategoryId;

    final filteredBundles = (selectedCat == null ||
            selectedCat == kCategoryFilterBundling)
        ? bundles.where((b) {
            if (query.isEmpty) return true;
            return b.bundle.name.toLowerCase().contains(query) ||
                b.componentSummary.toLowerCase().contains(query);
          }).toList()
        : const <BundleWithComponents>[];

    final filteredProducts = (selectedCat == kCategoryFilterBundling)
        ? const <ProductWithCategory>[]
        : products.where((p) {
            if (selectedCat != null && p.product.categoryId != selectedCat) {
              return false;
            }
            if (query.isEmpty) return true;
            return p.product.name.toLowerCase().contains(query) ||
                p.product.description.toLowerCase().contains(query) ||
                p.categoryName.toLowerCase().contains(query);
          }).toList();

    final totalMatches = filteredBundles.length + filteredProducts.length;
    final totalPages =
        totalMatches == 0 ? 1 : (totalMatches / kCatalogPageSize).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final startIdx = safePage * kCatalogPageSize;
    final endIdx = math.min(startIdx + kCatalogPageSize, totalMatches);
    final pageItemCount = math.max(0, endIdx - startIdx);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // FR-POS-02: Thin banner when Online mode is active
        if (posState.orderType == OrderType.online)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            color: AppColors.onlineSoft,
            child: Row(
              children: [
                const FaIcon(
                  FontAwesomeIcons.bagShopping,
                  size: 13,
                  color: AppColors.online,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mode Online aktif - menampilkan tarif harga Online',
                    style: AppTextStyles.captionMedium.copyWith(
                      color: AppColors.online,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Search & Category filter header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search input
              TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _currentPage = 0);
                  ref.read(posControllerProvider.notifier).setSearchQuery(value);
                },
                decoration: InputDecoration(
                  hintText: 'Cari menu, minuman, atau paket bundling...',
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(left: 14, right: 10),
                    child: FaIcon(
                      FontAwesomeIcons.magnifyingGlass,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                  suffixIcon: posState.searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const FaIcon(
                            FontAwesomeIcons.xmark,
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _currentPage = 0);
                            ref
                                .read(posControllerProvider.notifier)
                                .setSearchQuery('');
                          },
                        )
                      : null,
                  fillColor: AppColors.surface,
                ),
              ),
              const SizedBox(height: 10),

              // Filter Pills: Semua | Categories... | Bundling
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _CategoryPill(
                      label: 'Semua',
                      selected: selectedCat == null,
                      onTap: () {
                        setState(() => _currentPage = 0);
                        ref
                            .read(posControllerProvider.notifier)
                            .selectCategory(null);
                      },
                    ),
                    const SizedBox(width: 8),
                    for (final cat in categories) ...[
                      _CategoryPill(
                        label: cat.name,
                        selected: selectedCat == cat.id,
                        onTap: () {
                          setState(() => _currentPage = 0);
                          ref
                              .read(posControllerProvider.notifier)
                              .selectCategory(cat.id);
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    _CategoryPill(
                      label: 'Bundling',
                      icon: FontAwesomeIcons.layerGroup,
                      selected: selectedCat == kCategoryFilterBundling,
                      isAccent: true,
                      onTap: () {
                        setState(() => _currentPage = 0);
                        ref
                            .read(posControllerProvider.notifier)
                            .selectCategory(kCategoryFilterBundling);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Catalog Grid (6 items per page = 3x2)
        Expanded(
          child: productsAsync.isLoading && products.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : totalMatches == 0
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const FaIcon(
                              FontAwesomeIcons.boxOpen,
                              size: 36,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Tidak ada item yang cocok',
                              style: AppTextStyles.h3.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Coba kata kunci lain atau ubah filter kategori.',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 680
                            ? 3
                            : constraints.maxWidth >= 460
                                ? 2
                                : 1;
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            mainAxisExtent: 196,
                          ),
                          itemCount: pageItemCount,
                          itemBuilder: (context, pageIndex) {
                            final globalIndex = startIdx + pageIndex;
                            if (globalIndex < filteredBundles.length) {
                              final b = filteredBundles[globalIndex];
                              return ProductCard(
                                name: b.bundle.name,
                                subtitle: b.componentSummary,
                                categoryLabel: 'Bundling',
                                price: b.priceFor(posState.orderType),
                                stock: b.effectiveStock,
                                orderType: posState.orderType,
                                inCartQty:
                                    posState.qtyInCart('bundle', b.bundle.id),
                                isBundle: true,
                                savingsAmount:
                                    b.savingsFor(posState.orderType),
                                onTap: () {
                                  final err = ref
                                      .read(posControllerProvider.notifier)
                                      .addBundle(b, liveStockMap);
                                  if (err != null) _showStockWarning(err);
                                },
                              );
                            }

                            final p = filteredProducts[
                                globalIndex - filteredBundles.length];
                            return ProductCard(
                              name: p.product.name,
                              subtitle: p.product.description,
                              categoryLabel: p.categoryName,
                              price: p.priceFor(posState.orderType),
                              stock: p.product.stock,
                              orderType: posState.orderType,
                              inCartQty:
                                  posState.qtyInCart('product', p.product.id),
                              onTap: () {
                                final err = ref
                                    .read(posControllerProvider.notifier)
                                    .addProduct(p, liveStockMap);
                                if (err != null) _showStockWarning(err);
                              },
                            );
                          },
                        );
                      },
                    ),
        ),

        // Pagination Bar (6 items per page)
        if (totalPages > 1)
          _CatalogPaginationBar(
            currentPage: safePage,
            totalPages: totalPages,
            startItem: startIdx + 1,
            endItem: endIdx,
            totalItems: totalMatches,
            onPageSelected: _goToPage,
          ),
      ],
    );
  }
}

class _CatalogPaginationBar extends StatelessWidget {
  const _CatalogPaginationBar({
    required this.currentPage,
    required this.totalPages,
    required this.startItem,
    required this.endItem,
    required this.totalItems,
    required this.onPageSelected,
  });

  final int currentPage;
  final int totalPages;
  final int startItem;
  final int endItem;
  final int totalItems;
  final ValueChanged<int> onPageSelected;

  @override
  Widget build(BuildContext context) {
    final hasPrev = currentPage > 0;
    final hasNext = currentPage < totalPages - 1;

    // Show compact sliding window of at most 5 page numbers
    final int windowStart = math.max(
      0,
      math.min(currentPage - 2, totalPages - 5),
    );
    final int windowEnd = math.min(totalPages, windowStart + 5);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          Text(
            'Menampilkan $startItem–$endItem dari $totalItems item',
            style: AppTextStyles.numericCaption,
          ),
          const Spacer(),
          _PaginationButton(
            label: 'Sebelumnya',
            enabled: hasPrev,
            onTap: hasPrev ? () => onPageSelected(currentPage - 1) : null,
          ),
          const SizedBox(width: 6),
          for (var p = windowStart; p < windowEnd; p++) ...[
            _PageNumberChip(
              number: p + 1,
              selected: p == currentPage,
              onTap: () => onPageSelected(p),
            ),
            const SizedBox(width: 4),
          ],
          const SizedBox(width: 2),
          _PaginationButton(
            label: 'Berikutnya',
            enabled: hasNext,
            onTap: hasNext ? () => onPageSelected(currentPage + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _PaginationButton extends StatelessWidget {
  const _PaginationButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: enabled ? AppColors.surface : AppColors.surfaceSubtle,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: enabled ? AppColors.borderStrong : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.captionMedium.copyWith(
              color: enabled ? AppColors.textPrimary : AppColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _PageNumberChip extends StatelessWidget {
  const _PageNumberChip({
    required this.number,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.brandPrimary : AppColors.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? AppColors.brandPrimary : AppColors.border,
            ),
          ),
          child: Text(
            '$number',
            style: AppTextStyles.captionMedium.copyWith(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              fontFeatures: AppTextStyles.tabular,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.isAccent = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final FaIconData? icon;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    final activeBg = isAccent ? AppColors.brandAccent : AppColors.brandPrimary;
    return Material(
      color: selected ? activeBg : AppColors.surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? activeBg : AppColors.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                FaIcon(
                  icon,
                  size: 12,
                  color: selected ? Colors.white : AppColors.brandAccent,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTextStyles.captionMedium.copyWith(
                  color: selected ? Colors.white : AppColors.textPrimary,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
