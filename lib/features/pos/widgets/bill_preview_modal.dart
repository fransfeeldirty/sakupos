import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/platform_file.dart';
import '../../../core/widgets/receipt_bill_view.dart';
import '../../../core/widgets/touch_button.dart';
import '../../../data/db/app_database.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/finance_repository.dart';

/// Opens the 100% offline Receipt / Bill Preview modal for [transaction].
Future<void> showBillPreviewModal(
  BuildContext context, {
  required Transaction transaction,
  List<TransactionItem>? items,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _BillPreviewModal(
      transaction: transaction,
      initialItems: items,
    ),
  );
}

class _BillPreviewModal extends ConsumerStatefulWidget {
  const _BillPreviewModal({
    required this.transaction,
    this.initialItems,
  });

  final Transaction transaction;
  final List<TransactionItem>? initialItems;

  @override
  ConsumerState<_BillPreviewModal> createState() => _BillPreviewModalState();
}

class _BillPreviewModalState extends ConsumerState<_BillPreviewModal> {
  final GlobalKey _receiptBoundaryKey = GlobalKey();
  late Future<List<TransactionItem>> _itemsFuture;
  bool _exporting = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    _itemsFuture = widget.initialItems != null
        ? Future.value(widget.initialItems!)
        : ref
            .read(financeRepositoryProvider)
            .getTransactionItems(widget.transaction.id);
  }

  Future<void> _exportPng() async {
    if (_exporting) return;
    setState(() {
      _exporting = true;
      _statusMessage = null;
      _statusIsError = false;
    });

    try {
      final boundary = _receiptBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('Preview struk belum siap diekspor.');
      }

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw Exception('Gagal merender gambar PNG struk.');
      }

      final pngBytes = byteData.buffer.asUint8List();
      final safeInvoice = widget.transaction.invoiceNo
          .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final fileName = 'bill_$safeInvoice.png';

      final saved = await saveAndSharePng(
        fileName: fileName,
        pngBytes: pngBytes,
        subject: 'Struk ${widget.transaction.invoiceNo}',
      );

      if (mounted) {
        setState(() {
          _exporting = false;
          _statusMessage = 'Struk PNG disimpan: $saved';
          _statusIsError = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _exporting = false;
          _statusMessage = 'Gagal menyimpan struk PNG: $e';
          _statusIsError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final brand =
        ref.watch(brandSettingsProvider).value ?? const BrandSettings();
    final tx = widget.transaction;

    return Dialog(
      backgroundColor: AppColors.bgCanvas,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20),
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
                        Text('Preview Bill', style: AppTextStyles.h2),
                        Text(
                          '${tx.invoiceNo} • Format ${brand.billPaperWidth}',
                          style: AppTextStyles.numericCaption,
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
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: FutureBuilder<List<TransactionItem>>(
                  future: _itemsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'Gagal memuat item struk: ${snapshot.error}',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.captionMedium.copyWith(
                            color: AppColors.danger,
                          ),
                        ),
                      );
                    }

                    final lines = (snapshot.data ?? const [])
                        .map(
                          (item) => ReceiptBillLine(
                            itemName: item.itemName,
                            unitPrice: item.unitPrice,
                            qty: item.qty,
                            lineTotal: item.lineTotal,
                            isBundle: item.itemType == 'bundle',
                          ),
                        )
                        .toList();

                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Center(
                        child: RepaintBoundary(
                          key: _receiptBoundaryKey,
                          child: Container(
                            color: AppColors.surface,
                            child: ReceiptBillView(
                              brand: brand,
                              invoiceNo: tx.invoiceNo,
                              createdAt: tx.createdAt,
                              cashierName: tx.cashierName,
                              orderType: tx.orderType,
                              paymentMethod: tx.paymentMethod,
                              items: lines,
                              subtotal: tx.subtotal,
                              discountAmount: tx.discountAmount,
                              totalAmount: tx.totalAmount,
                              cashReceived: tx.cashReceived,
                              changeAmount: tx.changeAmount,
                              status: tx.status,
                              voidedByName: tx.voidedByName,
                              voidedAt: tx.voidedAt,
                              voidReason: tx.voidReason,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _statusIsError
                        ? AppColors.dangerSoft
                        : AppColors.successSoft,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: AppTextStyles.captionMedium.copyWith(
                      color:
                          _statusIsError ? AppColors.danger : AppColors.success,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TouchButton(
                      label: 'Tutup',
                      variant: TouchButtonVariant.outline,
                      expanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: TouchButton(
                      label: 'Simpan / Bagikan PNG',
                      icon: FontAwesomeIcons.floppyDisk,
                      variant: TouchButtonVariant.primary,
                      expanded: true,
                      loading: _exporting,
                      onPressed: _exportPng,
                    ),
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
