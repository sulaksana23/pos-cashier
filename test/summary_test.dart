import 'package:flutter_test/flutter_test.dart';
import 'package:pos_kasir/data/sale.dart';
import 'package:pos_kasir/logic/money.dart';
import 'package:pos_kasir/logic/summary.dart';

StoredSale sale(
  DateTime at,
  int total, {
  String method = 'Tunai',
  String product = 'Kopi',
  int qty = 1,
}) => StoredSale(
  clientId: '$at',
  account: '',
  payload: {},
  taken: {},
  soldAt: at,
  receipt: Receipt(
    number: 'TRX',
    store: [],
    cashier: '',
    order: '',
    lines: [ReceiptLine(product, qty, total ~/ qty, 0, '')],
    subtotal: total,
    discount: 0,
    tax: 0,
    total: total,
    paid: total,
    change: 0,
    method: method,
  ),
);

void main() {
  final now = DateTime(2026, 3, 1, 14, 30);

  test('today is compared with yesterday up to the same time', () {
    final summary = SalesSummary.of(
      [
        sale(DateTime(2026, 3, 1, 14, 10), 20000, method: 'QRIS'),
        sale(DateTime(2026, 3, 1, 6, 5), 10000, product: 'Teh', qty: 5),
        sale(DateTime(2026, 2, 28, 14), 20000),
        sale(DateTime(2026, 2, 28, 19), 90000),
      ],
      Period.today,
      now,
    );

    expect((summary.total, summary.count, summary.items), (30000, 2, 6));
    expect(
      (summary.average, summary.previous, summary.change),
      (15000, 20000, 50),
    );
    // The day opens with the early sale instead of at 8.
    expect(
      (summary.slots.first.label, summary.slots.first.amount),
      ('6', 10000),
    );
    expect(summary.slots[summary.peak].when, 'Pukul 14.00');
    expect(summary.methods.map((share) => share.name), ['QRIS', 'Tunai']);
    expect(summary.products.map((share) => share.name), ['Teh', 'Kopi']);
  });

  test('a week has one bar a day, across the end of a month', () {
    final summary = SalesSummary.of(
      [
        sale(DateTime(2026, 3, 1, 9), 1000),
        sale(DateTime(2026, 2, 23), 2000),
        sale(DateTime(2026, 2, 22, 23, 59), 4000),
        sale(DateTime(2026, 2, 22, 10), 8000),
      ],
      Period.week,
      now,
    );

    expect(
      [for (final slot in summary.slots) slot.amount],
      [
        2000, 0, 0, 0, 0, 0, 1000, //
      ],
    );
    expect(summary.slots.last.label, 'Min');
    expect(summary.previous, 8000);
  });

  test('without sales there is nothing to compare', () {
    final summary = SalesSummary.of([], Period.month, now);
    expect(
      (summary.slots.length, summary.average, summary.change),
      (30, 0, null),
    );
  });

  test('chart amounts are short', () {
    expect([950, 45500, 1000000, 1250000].map(ringkas), [
      '950',
      '45 rb',
      '1 jt',
      '1,2 jt',
    ]);
  });
}
