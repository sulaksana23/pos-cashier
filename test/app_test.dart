import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/api.dart';
import 'package:pos_kasir/logic/cart.dart';
import 'package:pos_kasir/main.dart';
import 'package:pos_kasir/widgets/keypad.dart';

import 'fakes.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, size, scale) in [
    ('phone', const Size(360, 740), 1.0),
    ('phone with large text', const Size(360, 740), 1.6),
    ('tablet', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('sells offline from sign-in to receipt on a $name', (
      tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final server = FakeServer();
      final store = (await tester.runAsync(openStore))!;
      final state = AppState(Api(server.client), store, MemoryVault());
      await tester.runAsync(state.start);
      state.introSeen = true;
      await tester.pumpWidget(PosApp(state));

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '192.168.1.10:8003');
      await tester.enterText(fields.at(1), 'sari@toko.id');
      await tester.enterText(fields.at(2), 'rahasia');
      await tester.ensureVisible(find.text('Masuk'));
      await tester.tap(find.text('Masuk'));
      await settle(tester);
      expect(find.text('Toko Uji'), findsOneWidget);

      server.up = false;
      await tester.tap(find.text('Kopi'));
      await tester.pumpAndSettle();
      if (size.width < 840) {
        await tester.tap(find.text('1 barang'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Bayar'));
      await tester.pumpAndSettle();
      for (final key in ['2', '0', '000']) {
        final button = find.descendant(
          of: find.byType(Keypad),
          matching: find.text(key),
        );
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pump();
      }
      expect(find.text('Rp 20.000'), findsOneWidget);
      await tester.tap(find.text('Selesaikan penjualan'));
      await settle(tester);

      expect(find.textContaining('Tersimpan di HP'), findsOneWidget);
      expect(find.text('Kembalian'), findsWidgets);
      await tester.tap(find.text('Selesai'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('1 penjualan belum terkirim'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(store.close);
    });
  }

  testWidgets('a removed item can be put back and never blocks paying', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 740)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeServer();
    final store = (await tester.runAsync(openStore))!;
    final state = AppState(Api(server.client), store, MemoryVault());
    await tester.runAsync(state.start);
    state.introSeen = true;
    await tester.runAsync(
      () => state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia'),
    );
    await tester.pumpWidget(PosApp(state));
    await settle(tester);

    await tester.tap(find.byTooltip('Tampilkan sebagai daftar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kopi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 barang'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Dismissible), const Offset(-340, 0));
    await tester.pumpAndSettle();
    expect(state.cart, isEmpty);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(state.cart.single.qty, 1);
    await tester.tap(find.byTooltip('Hapus'));
    state.add(CartLine(product: state.catalog!.products.single));
    await tester.pumpAndSettle();
    expect(find.text('Kopi dihapus.'), findsOneWidget);
    await tester.tap(find.text('Bayar'));
    await tester.pumpAndSettle();
    expect(find.byType(Keypad), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    for (final tab in ['Shift', 'Akun']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(store.close);
  });
}
