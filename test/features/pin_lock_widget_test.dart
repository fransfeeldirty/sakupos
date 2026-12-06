import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:seporsi_mini_pos/app.dart';
import 'package:seporsi_mini_pos/data/db/app_database.dart';

import '../test_helpers.dart';

class _TestDatabaseController extends DatabaseController {
  _TestDatabaseController(this._db);
  final AppDatabase _db;

  @override
  AppDatabase build() => _db;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  Future<void> enterPin(WidgetTester tester, String pin) async {
    for (final ch in pin.split('')) {
      await tester.tap(find.text(ch).last);
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  /// Unmounts widget tree and flushes Drift's StreamQueryStore `Duration.zero`
  /// cleanup timer cleanly before closing the in-memory database.
  Future<void> teardownApp(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));
    await db.close();
  }

  testWidgets('Admin login opens POS with CMS button; Staff hides CMS button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedTestFixtures(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
        ],
        child: const SeporsiApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Starts at PIN Lock Screen
    expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);

    // 2. Wrong PIN displays exact PRD error message
    await enterPin(tester, '999999');
    expect(
      find.text('PIN salah. Periksa kembali 6 digit PIN Anda.'),
      findsOneWidget,
    );

    // 3. Valid Staff PIN (Budi: 654321) opens POS WITHOUT CMS button
    await enterPin(tester, '654321');
    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('CMS Admin'), findsNothing);
    expect(find.text('Choco Muffin'), findsOneWidget);

    // 4. Switch user back to Lock Screen
    await tester.tap(find.text('Ganti User'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan 6 Digit PIN'), findsOneWidget);

    // 5. Valid Admin PIN (Admin: 123456) opens POS WITH CMS button
    await enterPin(tester, '123456');
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('CMS Admin'), findsOneWidget);

    await teardownApp(tester, db);
  });

  testWidgets('5 consecutive wrong PIN attempts locks numpad for 30s (FR-AUTH-02)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedTestFixtures(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
        ],
        child: const SeporsiApp(),
      ),
    );
    await tester.pumpAndSettle();

    for (var i = 0; i < 5; i++) {
      for (final ch in '000000'.split('')) {
        await tester.tap(find.text(ch).last);
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(
      find.textContaining('Numpad dikunci sementara. Coba lagi dalam'),
      findsOneWidget,
    );

    // Advance 31 seconds so cooldown timer finishes cleanly
    await tester.pump(const Duration(seconds: 31));
    await teardownApp(tester, db);
  });

  testWidgets('Portrait orientation is blocked with landscape-only guard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(768, 1024);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedTestFixtures(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
        ],
        child: const SeporsiApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Putar Perangkat ke Mode Landscape'), findsOneWidget);
    expect(find.text('Masukkan 6 Digit PIN'), findsNothing);

    await teardownApp(tester, db);
  });

  testWidgets('POS Dual Pricing toggle & CMS navigation work cleanly in landscape 1280x800', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedTestFixtures(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
        ],
        child: const SeporsiApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Login as Admin (123456)
    await enterPin(tester, '123456');

    // Toggle to Online mode -> displays online banner & Online prices
    await tester.tap(find.text('Online'));
    await tester.pumpAndSettle();
    expect(
      find.text('Mode Online aktif — menampilkan tarif harga Online'),
      findsOneWidget,
    );

    // Tap Choco Muffin to add to cart (Online price Rp 15.000)
    await tester.tap(find.text('Choco Muffin'));
    await tester.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);

    // Verify 6-item pagination (7 seeded items -> page 1 shows 1–6, page 2 shows 7–7)
    expect(find.text('Menampilkan 1–6 dari 7 item'), findsOneWidget);
    expect(find.text('Matcha Latte'), findsNothing);
    await tester.tap(find.text('Berikutnya'));
    await tester.pumpAndSettle();
    expect(find.text('Menampilkan 7–7 dari 7 item'), findsOneWidget);
    expect(find.text('Matcha Latte'), findsOneWidget);

    // Navigate to CMS Admin and verify menu page & compact CTA button
    await tester.tap(find.text('CMS Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Kategori & Menu'), findsAtLeastNWidgets(1));

    final addMenuBtnSize = tester.getSize(find.text('Tambah Menu'));
    expect(addMenuBtnSize.width, lessThan(200));

    await teardownApp(tester, db);
  });

  testWidgets('Realme Pad Mini (1340x800px @ 1.5x DPR -> 893x533dp) renders full split-view POS & CMS cleanly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1340, 800);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedTestFixtures(db);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
        ],
        child: const SeporsiApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Login as Admin on Realme Pad Mini viewport
    await enterPin(tester, '123456');

    // Verify full landscape split-view is active (Cart panel visible directly, NOT compact bottom bar)
    expect(find.text('Keranjang'), findsOneWidget);
    expect(find.text('Lihat Keranjang'), findsNothing);
    expect(find.text('CMS Admin'), findsOneWidget);

    // Navigate to CMS and verify permanent sidebar renders cleanly
    await tester.tap(find.text('CMS Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Kembali ke Kasir'), findsOneWidget);

    await teardownApp(tester, db);
  });

  testWidgets('Custom brand logo & name render cleanly on PIN Lock, POS Top Bar, and CMS Sidebar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await seedTestFixtures(db);

    // 1x1 transparent PNG data URI (matches web custom logo storage)
    const tinyPngDataUri =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: 'store_name', value: 'Daya Group'),
        );
    await db.into(db.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: 'store_logo_path', value: tinyPngDataUri),
        );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWith(() => _TestDatabaseController(db)),
        ],
        child: const SeporsiApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify PIN Lock screen shows custom brand name
    expect(find.text('Daya Group'), findsOneWidget);

    // Login as Admin and verify POS Top Bar renders custom brand cleanly without layout error
    await enterPin(tester, '123456');
    expect(find.text('Daya Group'), findsOneWidget);

    // Navigate to CMS and verify sidebar renders custom brand
    await tester.tap(find.text('CMS Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Daya Group'), findsOneWidget);

    await teardownApp(tester, db);
  });
}
