import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/api.dart';
import 'package:pos_kasir/data/local_store.dart';
import 'package:pos_kasir/data/sale.dart';
import 'package:pos_kasir/logic/cart.dart';

import 'fakes.dart';

void main() {
  late FakeServer server;
  late LocalStore store;
  late MemoryVault vault;
  late AppState state;

  setUp(() async {
    server = FakeServer();
    store = await openStore();
    vault = MemoryVault();
    state = AppState(Api(server.client), store, vault);
    await state.start();
    await state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
    await pumpEventQueue();
  });

  tearDown(() async {
    await pumpEventQueue();
    await store.close();
  });

  void fillCart([int qty = 2]) =>
      state.add(CartLine(product: state.catalog!.products.single, qty: qty));

  Future<StoredSale> sell([int qty = 2]) {
    fillCart(qty);
    return state.checkout(Checkout(method: 'cash', paid: 100000));
  }

  test('online sales get the server number straight away', () async {
    final sale = await sell();
    await pumpEventQueue();

    expect(sale.status, SaleStatus.synced);
    expect(sale.receipt.number, 'TRX-1');
    expect(server.received.single.containsKey('sold_at'), isFalse);
    expect(state.cart, isEmpty);
    expect(state.stockOf(state.catalog!.products.single), 8);
  });

  test(
    'offline sales wait, take stock, and are sent once back online',
    () async {
      server.up = false;
      final sale = await sell(3);

      expect(sale.status, SaleStatus.pending);
      expect(sale.receipt.number, startsWith('OFF-'));
      expect(sale.receipt.change, 70000);
      expect(state.online, isFalse);
      expect(state.stockOf(state.catalog!.products.single), 7);

      server.up = true;
      await state.sync();

      expect(state.waiting, isEmpty);
      expect(state.online, isTrue);
      expect(server.received.single['sold_at'], endsWith('Z'));
      expect(state.stockOf(state.catalog!.products.single), 7);
    },
  );

  test('an unchanged catalog is not sent again, a changed one is', () async {
    final before = state.catalog;
    final at = state.catalogAt!;
    server.unchanged = 0;
    await state.sync();
    expect(server.unchanged, 1);
    expect(state.catalog, same(before));
    expect(state.catalogAt!.isAfter(at), isTrue);

    server.stock = 4;
    await state.sync();
    expect(state.stockOf(state.catalog!.products.single), 4);
  });

  test('stock stays right after a restart when a sale was restocked', () async {
    await sell(3);
    await pumpEventQueue();
    server.stock = 10;
    await state.sync();
    await state.sync();
    expect(state.stockOf(state.catalog!.products.single), 10);

    server.up = false;
    final again = AppState(Api(server.client), store, vault);
    await again.start();
    expect(again.stockOf(again.catalog!.products.single), 10);
  });

  test('signing out and in again gets the whole catalog', () async {
    await state.signOut();
    await state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
    expect(state.catalog, isNotNull);
  });

  test('a sale whose answer was lost is recorded once', () async {
    server.dropsAnswers = true;
    final sale = await sell();
    expect(sale.status, SaleStatus.pending);

    server.dropsAnswers = false;
    await state.sync();

    expect(server.received, hasLength(2));
    expect(server.recorded, hasLength(1));
    expect(state.waiting, isEmpty);
  });

  test('a refused checkout keeps the cart and stores nothing', () async {
    server.refuse = refusal('items', 'Stok Kopi tidak cukup.');

    await expectLater(sell(), throwsA(isA<Refused>()));

    expect(state.cart, hasLength(1));
    expect(state.sales, isEmpty);
    expect(await store.sales('http://192.168.1.10:8003|1'), isEmpty);
  });

  test('a refused queued sale waits for the cashier', () async {
    server.up = false;
    await sell();
    server
      ..up = true
      ..refuse = refusal('items', 'Harga sudah berubah.');
    await state.sync();

    expect(state.waiting.single.status, SaleStatus.refused);
    expect(state.waiting.single.error, 'Harga sudah berubah.');

    server.refuse = null;
    await state.sync();
    expect(state.waiting, hasLength(1), reason: 'not retried by itself');
    await state.sync(retryRefused: true);
    expect(state.waiting, isEmpty);
  });

  test('a sale waiting for a shift is retried by itself', () async {
    server.up = false;
    await sell();
    server
      ..up = true
      ..refuse = refusal('shift', 'Buka shift dulu.');
    await state.sync();
    expect(state.waiting.single.status, SaleStatus.pending);
    expect(state.waiting.single.error, 'Buka shift dulu.');

    server.refuse = null;
    await state.sync();
    expect(state.waiting, isEmpty);
  });

  test('an expired session keeps selling until the cashier signs in', () async {
    server.refuse = unauthenticated();
    final sale = await sell();
    expect(sale.status, SaleStatus.pending);
    expect(state.signedOut, isTrue);

    server.refuse = null;
    await state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
    await pumpEventQueue();
    expect(state.waiting, isEmpty);
    expect(server.recorded, hasLength(1));
  });

  test('another cashier does not see or send the queue', () async {
    server.up = false;
    await sell();
    await state.signOut();
    server
      ..up = true
      ..userId = 2;
    await state.signIn('192.168.1.10:8003', 'budi@toko.id', 'rahasia');
    await pumpEventQueue();
    expect(state.sales, isEmpty);
    expect(server.recorded, isEmpty);

    await state.signOut();
    server.userId = 1;
    await state.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
    await pumpEventQueue();
    expect(server.recorded, hasLength(1));
  });

  test('the queue survives closing the app, even halfway through', () async {
    final folder = await Directory.systemTemp.createTemp('pos_kasir');
    addTearDown(() => folder.delete(recursive: true));
    final path = '${folder.path}/pos.db';
    final first = await openStore(path);
    final app = AppState(Api(server.client), first, vault);
    await app.signIn('192.168.1.10:8003', 'sari@toko.id', 'rahasia');
    await pumpEventQueue();
    server.up = false;
    app.add(CartLine(product: app.catalog!.products.single));
    final sale = await app.checkout(Checkout(method: 'cash', paid: 10000));
    await first.save(sale.copyWith(status: SaleStatus.sending));
    await first.close();

    server.up = true;
    final second = await openStore(path);
    final again = AppState(Api(server.client), second, vault);
    await again.start();
    expect(again.catalog!.storeName, 'Toko Uji');
    expect(again.waiting.single.status, SaleStatus.pending);
    await again.sync();
    expect(again.waiting, isEmpty);
    await second.close();
  });

  test('the cart stops at the stock', () {
    fillCart(10);
    final product = state.catalog!.products.single;

    expect(state.add(CartLine(product: product)), isFalse);
    expect(state.setQty(state.cart.single, 11), isFalse);
    expect(state.setQty(state.cart.single, 9), isTrue);
  });

  test('passwords only go unencrypted inside the shop network', () {
    expect(serverAddress('192.168.1.10:8003/'), 'http://192.168.1.10:8003');
    expect(serverAddress('pos.toko.id'), 'https://pos.toko.id');
    expect(serverAddress('https://pos.toko.id/login'), 'https://pos.toko.id');
    expect(() => serverAddress('http://pos.toko.id'), throwsFormatException);
    expect(() => serverAddress(''), throwsFormatException);
  });
}
