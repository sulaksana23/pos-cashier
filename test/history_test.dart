import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/api.dart';
import 'package:pos_kasir/logic/cart.dart';
import 'package:pos_kasir/main.dart';
import 'package:pos_kasir/widgets/bar_chart.dart';

import 'fakes.dart';

void main() {
  // Real letter widths, or the large text says nothing about what fits.
  setUpAll(() async {
    final manifest = await rootBundle.loadStructuredData(
      'FontManifest.json',
      (json) async => jsonDecode(json) as List,
    );
    for (final family in manifest.cast<Map<String, dynamic>>()) {
      final loader = FontLoader(family['family'] as String);
      for (final font in family['fonts'] as List) {
        loader.addFont(
          rootBundle.load((font as Map<String, dynamic>)['asset'] as String),
        );
      }
      await loader.load();
    }
  });

  for (final (size, scale) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.6),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('sums up and finds sales, at $size and text x$scale', (
      tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final server = FakeServer()..role = 'admin';
      final store = (await tester.runAsync(openStore))!;
      final state = AppState(Api(server.client), store, MemoryVault());
      await tester.runAsync(() async {
        await state.start();
        await state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
        await pumpEventQueue();
        server.up = false;
        state.add(CartLine(product: state.catalog!.products.single, qty: 2));
        await state.checkout(Checkout(method: 'qris', paid: 0));
      });
      state.introSeen = true;
      await tester.pumpWidget(PosApp(state));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Terlaris'));
      await tester.pumpAndSettle();
      expect(find.text('Kopi'), findsOneWidget);

      // An unsent sale opens the list, where it can be sent.
      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('2x Kopi'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'teh');
      await tester.pumpAndSettle();
      expect(find.text('2x Kopi'), findsNothing);
      await tester.enterText(find.byType(TextField).last, 'kopi');
      await tester.pumpAndSettle();
      expect(find.text('2x Kopi'), findsOneWidget);

      await tester.tap(find.text('Ringkasan'));
      await tester.pumpAndSettle();
      expect(find.text('Penjualan di HP ini, 1 belum terkirim'), findsOne);
      for (final period in ['7 hari', '30 hari', 'Hari ini']) {
        await tester.tap(find.text(period));
        await tester.pumpAndSettle();
        expect(find.text('Rp 20.000'), findsWidgets);
      }
      await tester.ensureVisible(find.byType(SalesChart));
      await tester.pumpAndSettle();
      expect(find.textContaining('Paling ramai'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(SalesChart),
          matching: find.byType(GestureDetector),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Paling ramai'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('1 transaksi'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView).last,
              matching: find.byType(Scrollable),
            )
            .first,
      );

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(store.close);
    });
  }

  testWidgets('a cashier sees unsent sales only, and no history', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeServer();
    final store = (await tester.runAsync(openStore))!;
    final state = AppState(Api(server.client), store, MemoryVault());
    Future<void> sell(int qty) async {
      state.add(CartLine(product: state.catalog!.products.single, qty: qty));
      await state.checkout(Checkout(method: 'qris', paid: 0));
      await pumpEventQueue();
    }

    await tester.runAsync(() async {
      await state.start();
      await state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
      await pumpEventQueue();
      await sell(1);
      server.up = false;
      await sell(2);
    });
    state.introSeen = true;
    await tester.pumpWidget(PosApp(state));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat'), findsNothing);

    await tester.tap(find.byTooltip('1 penjualan belum terkirim'));
    await tester.pumpAndSettle();
    expect(find.text('2x Kopi'), findsOneWidget);
    expect(find.text('TRX-1'), findsNothing);
    expect(find.text('Ringkasan'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 penjualan belum terkirim'));
    await tester.pumpAndSettle();
    server.up = true;
    await tester.runAsync(() async {
      await tester.tap(find.text('Kirim 1 penjualan sekarang'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(state.waiting, isEmpty);
    expect(find.byType(ListTile), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(store.close);
  });
}
