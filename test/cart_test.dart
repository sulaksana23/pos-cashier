import 'package:flutter_test/flutter_test.dart';
import 'package:pos_kasir/data/catalog.dart';
import 'package:pos_kasir/logic/cart.dart';
import 'package:pos_kasir/screens/checkout_screen.dart';

Catalog catalog({
  double tax = 0,
  int rounding = 0,
  List<Promotion> promotions = const [],
}) => Catalog(
  sessionKey: '1-1',
  userId: 1,
  userName: 'Kasir',
  storeName: 'Toko',
  taxRate: tax,
  cashRounding: rounding,
  promotions: promotions,
);

Product product({int id = 1, int price = 10000, int? min, int? wholesale}) =>
    Product(
      id: id,
      name: 'P$id',
      price: price,
      stock: 100,
      category: 'Minuman',
      wholesaleMinQty: min,
      wholesalePrice: wholesale,
    );

void main() {
  test('wholesale counts every line of the product, packs included', () {
    final p = product(min: 12, wholesale: 8000);
    final box = ProductUnit(1, 'Dus', 10, 75000);
    final totals = Totals.of(
      [CartLine(product: p, qty: 2), CartLine(product: p, unit: box)],
      catalog(),
      cash: false,
    );

    expect(totals.lines[0].price, 8000);
    expect(totals.lines[1].price, 75000);
    expect(totals.total, 91000);
  });

  test('option prices are part of the unit price', () {
    final totals = Totals.of(
      [
        CartLine(
          product: product(),
          qty: 2,
          options: [ModifierOption(1, 'Besar', 3000)],
        ),
      ],
      catalog(),
      cash: false,
    );

    expect(totals.total, 26000);
  });

  test('the promotion that saves most wins', () {
    final totals = Totals.of(
      [CartLine(product: product(), qty: 3)],
      catalog(
        promotions: [
          Promotion(name: '10%', kind: 'percent', percent: 10),
          Promotion(name: '2+1', kind: 'free_items', buyQty: 2, freeQty: 1),
          Promotion(name: 'Lain', kind: 'percent', percent: 90, productId: 9),
        ],
      ),
      cash: false,
    );

    expect(totals.lines.single.promotion, '2+1');
    expect(totals.total, 20000);
  });

  test('tax follows the discount and rounds half up', () {
    final totals = Totals.of(
      [CartLine(product: product())],
      catalog(tax: 11),
      cash: false,
      discount: 1000,
    );

    expect(totals.tax, 990);
    expect(totals.total, 9990);
    expect([50, 150, 250, 249].map((a) => taxOn(a, 1)), [1, 2, 3, 2]);
    expect(taxOn(10020, 2.5), 251);
  });

  test('only cash totals are rounded down', () {
    final cart = [CartLine(product: product(price: 10750))];

    expect(Totals.of(cart, catalog(rounding: 500), cash: true).total, 10500);
    expect(Totals.of(cart, catalog(rounding: 500), cash: false).total, 10750);
  });

  test('a discount never exceeds the total and is held to the limit', () {
    final totals = Totals.of(
      [CartLine(product: product())],
      catalog(),
      cash: true,
      discount: 99999,
    );

    expect(totals.total, 0);
    expect(totals.overLimit(100), isFalse);
    expect(totals.overLimit(20), isTrue);
  });

  test('quick amounts start at the exact total', () {
    expect(quickAmounts(23500), [23500, 25000, 30000, 40000, 50000, 100000]);
    expect(quickAmounts(0), isEmpty);
  });
}
