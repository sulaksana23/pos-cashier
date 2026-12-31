import 'dart:math';

import '../data/catalog.dart';

class CartLine {
  CartLine({
    required this.product,
    this.unit,
    this.options = const [],
    this.note = '',
    this.qty = 1,
  });

  final Product product;
  final ProductUnit? unit;
  final List<ModifierOption> options;
  String note;
  int qty;

  int get baseQty => qty * (unit?.qty ?? 1);
  String get name =>
      unit == null ? product.name : '${product.name} (${unit!.name})';
  String get optionLabel => options.map((o) => o.name).join(', ');
  List<int> get modifierIds => options.map((o) => o.id).toList()..sort();

  bool matches(CartLine other) =>
      product.id == other.product.id &&
      unit?.id == other.unit?.id &&
      note.trim() == other.note.trim() &&
      modifierIds.join(',') == other.modifierIds.join(',');
}

/// A line with the price, promotion and totals checkout gives it.
class PricedLine {
  PricedLine(this.line, this.price, this.promotion, this.discount);

  final CartLine line;
  final int price;
  final String? promotion;
  final int discount;

  int get subtotal => price * line.qty;
  int get net => subtotal - discount;
}

/// The totals of a cart. Follows the server's `actions/sales.rs`, whose result must be the same:
/// the total printed offline is the one the server later checks.
class Totals {
  Totals._({
    required this.lines,
    required this.subtotal,
    required this.manualDiscount,
    required this.discount,
    required this.tax,
    required this.rounding,
    required this.total,
  });

  factory Totals.of(
    List<CartLine> cart,
    Catalog catalog, {
    required bool cash,
    int discount = 0,
  }) {
    final requested = <int, int>{};
    for (final line in cart) {
      requested.update(
        line.product.id,
        (qty) => qty + line.baseQty,
        ifAbsent: () => line.baseQty,
      );
    }

    final lines = [
      for (final line in cart)
        _price(line, requested[line.product.id]!, catalog.promotions),
    ];
    final subtotal = lines.fold<int>(0, (sum, line) => sum + line.subtotal);
    final net = lines.fold<int>(0, (sum, line) => sum + line.net);
    final manual = discount.clamp(0, net);
    final taxable = net - manual;
    final tax = taxOn(taxable, catalog.taxRate);
    final due = taxable + tax;
    final rounding = cash && catalog.cashRounding > 0 && due > 0
        ? due % catalog.cashRounding
        : 0;

    return Totals._(
      lines: lines,
      subtotal: subtotal,
      manualDiscount: manual,
      discount: subtotal - taxable,
      tax: tax,
      rounding: rounding,
      total: due - rounding,
    );
  }

  final List<PricedLine> lines;
  final int subtotal;

  /// Given by the cashier by hand.
  final int manualDiscount;

  /// Promotions and the manual discount together.
  final int discount;
  final int tax;
  final int rounding;
  final int total;

  int get promotionDiscount => discount - manualDiscount;

  bool overLimit(int maxPercent) =>
      manualDiscount > 0 && manualDiscount * 100 > subtotal * maxPercent;
}

/// Whole-number arithmetic, so 2.5% never lands a rupiah off because of floating point.
int taxOn(int amount, double rate) =>
    (amount * (rate * 100).round() + 5000) ~/ 10000;

PricedLine _price(CartLine line, int requested, List<Promotion> promotions) {
  final product = line.product;
  final wholesale =
      product.wholesalePrice != null &&
      product.wholesaleMinQty != null &&
      requested >= product.wholesaleMinQty!;
  final base =
      line.unit?.price ?? (wholesale ? product.wholesalePrice! : product.price);
  final price = base + line.options.fold<int>(0, (sum, o) => sum + o.price);
  final subtotal = price * line.qty;

  String? name;
  var best = 0;
  for (final promotion in promotions) {
    final covers = promotion.productId != null
        ? promotion.productId == product.id
        : promotion.category == null || promotion.category == product.category;
    if (!covers) continue;

    final group = promotion.buyQty + promotion.freeQty;
    final raw = promotion.kind == 'free_items'
        ? (promotion.buyQty > 0 && promotion.freeQty > 0
              ? line.qty ~/ group * promotion.freeQty * price
              : 0)
        : subtotal * promotion.percent ~/ 100;
    final amount = min(raw, subtotal);
    if (amount > best) {
      best = amount;
      name = promotion.name;
    }
  }

  return PricedLine(line, price, name, best);
}
