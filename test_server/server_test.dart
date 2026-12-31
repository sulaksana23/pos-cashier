import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/api.dart';
import 'package:pos_kasir/data/sale.dart';
import 'package:pos_kasir/logic/cart.dart';

import '../test/fakes.dart';

class Switch extends http.BaseClient {
  final _real = http.Client();
  bool up = true;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      up ? _real.send(request) : throw http.ClientException('offline');
}

/// Runs against a real POS server with a throwaway database. See the README.
void main() {
  test('sells online, offline and closes a shift', () async {
    final network = Switch();
    final store = await openStore();
    final state = AppState(Api(network), store, MemoryVault());
    await state.start();
    await expectLater(
      state.signIn('127.0.0.1:8013', 'uji@example.com', 'salah'),
      throwsA(isA<Refused>()),
    );
    await state.signIn('127.0.0.1:8013', 'uji@example.com', 'password123');
    await state.sync();
    await state.openShift(100000);
    final product = state.catalog!.products.single;
    final before = product.stock;

    state.add(CartLine(product: product, qty: 2, note: 'tanpa gula'));
    state.order.discount = 300;
    final online = await state.checkout(Checkout(method: 'cash', paid: 50000));
    // 20.300 - 300 = 20.000, plus 11% tax, rounded down to 500.
    expect(online.status, SaleStatus.synced);
    expect(online.receipt.total, 22000);
    expect(online.receipt.change, 28000);

    network.up = false;
    state.add(CartLine(product: product, qty: 3));
    final offline = await state.checkout(Checkout(method: 'qris', paid: 0));
    expect(offline.status, SaleStatus.pending);
    network.up = true;
    while (state.syncing) {
      await pumpEventQueue();
    }
    await state.sync();
    expect(state.waiting, isEmpty);
    final sent = state.sales.first.receipt;
    expect(sent.number, startsWith('TRX-'));
    expect(sent.total, offline.receipt.total);
    expect(state.catalog!.products.single.stock, before - 5);

    final shift = await state.shift();
    expect(await state.closeShift(shift!['id'] as int, 122000), 0);
    await state.signOut();
    await store.close();
  });
}
