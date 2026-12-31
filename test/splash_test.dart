import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pos_kasir/screens/splash_screen.dart';

void main() {
  const app = MaterialApp(home: Text('Kasir siap'));

  testWidgets('the opening animation waits for the app and then leaves', (
    tester,
  ) async {
    final loading = Completer<Widget>();
    await tester.pumpWidget(SplashGate(load: () => loading.future));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('POS Kasir'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);

    loading.complete(app);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Kasir siap'), findsOneWidget);
    expect(find.text('POS Kasir'), findsNothing);
  });

  testWidgets('a failed start can be tried again', (tester) async {
    var tries = 0;
    await tester.pumpWidget(
      SplashGate(
        load: () async => tries++ == 0 ? throw StateError('rusak') : app,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Kasir siap'), findsOneWidget);
  });
}
