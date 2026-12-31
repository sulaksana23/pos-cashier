import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/api.dart';
import 'package:pos_kasir/main.dart';

import 'fakes.dart';

void main() {
  // The pictures have a fixed size, so they are measured with the app's own font.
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
    (const Size(740, 360), 1.0),
  ]) {
    testWidgets('the introduction shows once, at $size and text x$scale', (
      tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final store = (await tester.runAsync(openStore))!;
      final state = AppState(Api(FakeServer().client), store, MemoryVault());
      await tester.runAsync(state.start);
      await tester.pumpWidget(PosApp(state));
      await tester.pumpAndSettle();

      for (final title in ['Buka shift', 'Ketuk produk', 'Terima pembayaran']) {
        expect(find.text(title), findsWidgets);
        await tester.tap(find.text('Lanjut'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Tetap jualan saat offline'), findsOneWidget);
      await tester.tap(find.text('Mulai berjualan'));
      await tester.pumpAndSettle();
      expect(find.text('Masuk untuk mulai berjualan.'), findsOneWidget);

      final reopened = AppState(Api(FakeServer().client), store, MemoryVault());
      await tester.runAsync(reopened.start);
      expect(reopened.introSeen, isTrue);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(store.close);
    });
  }
}
