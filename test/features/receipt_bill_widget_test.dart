import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:seporsi_mini_pos/core/theme/app_theme.dart';
import 'package:seporsi_mini_pos/core/widgets/receipt_bill_view.dart';
import 'package:seporsi_mini_pos/data/repositories/backup_repository.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.build(),
      home: Scaffold(
        body: SingleChildScrollView(child: Center(child: child)),
      ),
    );
  }

  group('ReceiptBillView', () {
    testWidgets('renders brand info, items, discount, cash change, and hides logo when disabled', (
      tester,
    ) async {
      const brand = BrandSettings(
        storeName: 'Kedai Kopi Nusantara',
        storeTagline: 'Coffee & Bakery',
        storeAddress: 'Jl. Merdeka No. 45, Bandung',
        storePhone: '0812-3456-7890',
        receiptFooter: 'Terima kasih telah berkunjung!',
        billShowLogo: false,
        billPaperWidth: '58mm',
      );

      await tester.pumpWidget(
        wrap(
          ReceiptBillView(
            brand: brand,
            invoiceNo: 'INV-20261207-001',
            createdAt: DateTime(2026, 12, 7, 14, 30),
            cashierName: 'Budi',
            orderType: 'dine_in',
            paymentMethod: 'cash',
            items: const [
              ReceiptBillLine(
                itemName: 'Kopi Susu Gula Aren',
                unitPrice: 18000,
                qty: 2,
                lineTotal: 36000,
              ),
            ],
            subtotal: 36000,
            discountAmount: 3600,
            totalAmount: 32400,
            cashReceived: 50000,
            changeAmount: 17600,
          ),
        ),
      );

      expect(find.text('Kedai Kopi Nusantara'), findsOneWidget);
      expect(find.text('Jl. Merdeka No. 45, Bandung'), findsOneWidget);
      expect(find.text('0812-3456-7890'), findsOneWidget);
      expect(find.text('INV-20261207-001'), findsOneWidget);
      expect(find.text('Kopi Susu Gula Aren'), findsOneWidget);
      expect(find.text('Diskon'), findsOneWidget);
      expect(find.text('Uang Diterima'), findsOneWidget);
      expect(find.text('Kembalian'), findsOneWidget);
      expect(find.text('Terima kasih telah berkunjung!'), findsOneWidget);
      expect(find.byKey(const Key('receipt_bill_logo')), findsNothing);
    });

    testWidgets('omits empty optional fields, hides discount when 0, and shows VOID banner', (
      tester,
    ) async {
      const brand = BrandSettings(
        storeName: 'Warung Maju',
        storeAddress: '',
        storePhone: '',
        receiptFooter: '',
        billShowLogo: true,
        billPaperWidth: '80mm',
      );

      await tester.pumpWidget(
        wrap(
          ReceiptBillView(
            brand: brand,
            invoiceNo: 'INV-20261207-002',
            createdAt: DateTime(2026, 12, 7, 15, 0),
            cashierName: 'Admin',
            orderType: 'online',
            paymentMethod: 'qris',
            items: const [
              ReceiptBillLine(
                itemName:
                    'Paket Hemat Komplit Dengan Nama Menu Yang Sangat Panjang Sekali Untuk Uji Wrap',
                unitPrice: 25000,
                qty: 1,
                lineTotal: 25000,
                isBundle: true,
              ),
            ],
            subtotal: 25000,
            discountAmount: 0,
            totalAmount: 25000,
            cashReceived: 25000,
            changeAmount: 0,
            status: 'voided',
            voidedByName: 'Admin',
            voidedAt: DateTime(2026, 12, 7, 15, 5),
            voidReason: 'Pelanggan batal',
          ),
        ),
      );

      expect(find.byKey(const Key('receipt_bill_logo')), findsOneWidget);
      expect(find.text('Diskon'), findsNothing);
      expect(find.text('Uang Diterima'), findsNothing);
      expect(find.text('VOID (DIBATALKAN)'), findsOneWidget);
      expect(find.textContaining('Pelanggan batal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
