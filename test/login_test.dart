import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/api.dart';
import 'package:pos_kasir/main.dart';

import 'fakes.dart';

void main() {
  testWidgets('a returning cashier only types the password', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = FakeServer();
    final store = (await tester.runAsync(openStore))!;
    final state = AppState(Api(server.client), store, MemoryVault());
    await tester.runAsync(() async {
      await state.start();
      await state.signIn('192.168.1.10:8003', ' sari@toko.id ', 'rahasia');
      await pumpEventQueue();
      await state.signOut();
    });
    state.introSeen = true;
    await tester.pumpWidget(PosApp(state));
    await tester.pumpAndSettle();

    Future<void> submit() async {
      await tester.ensureVisible(find.text('Masuk'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Masuk'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
    }

    expect(find.text('sari@toko.id'), findsOneWidget);
    expect(find.text('Alamat server'), findsNothing);
    expect(find.text('192.168.1.10:8003'), findsOneWidget);

    await submit();
    expect(find.text('Isi password Anda.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'rahasia');
    await tester.pump();
    expect(find.text('Isi password Anda.'), findsNothing);

    // The address may have changed, so it comes back when nothing answers.
    server.up = false;
    await submit();
    expect(find.textContaining('Server tidak bisa dihubungi'), findsOneWidget);
    expect(find.text('Alamat server'), findsOneWidget);

    server.up = true;
    await submit();
    expect(find.text('Toko Uji'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(store.close);
  });
}
