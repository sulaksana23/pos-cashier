import '../data/sale.dart';

enum Period {
  today('Hari ini', 1),
  week('7 hari', 7),
  month('30 hari', 30);

  const Period(this.label, this.days);

  final String label;
  final int days;
}

/// One hour or one day of the chart.
class Slot {
  Slot(this.label, this.when);

  /// Short, for under the bar.
  final String label;

  /// In full, for when the bar is picked.
  final String when;
  int amount = 0;
}

/// A payment method or product with what it brought in.
class Share {
  Share(this.name);

  final String name;
  int count = 0;
  int amount = 0;
}

const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// What the sales on this phone add up to in one period.
class SalesSummary {
  SalesSummary._(this.slots);

  factory SalesSummary.of(List<StoredSale> sales, Period period, DateTime now) {
    final start = _before(
      DateTime(now.year, now.month, now.day),
      period.days - 1,
    );
    final inside = [
      for (final sale in sales)
        if (!sale.soldAt.isBefore(start) && !sale.soldAt.isAfter(now)) sale,
    ];

    // Shop hours, stretched when something was sold outside them.
    var open = 8;
    var close = 20;
    for (final sale in inside) {
      if (sale.soldAt.hour < open) open = sale.soldAt.hour;
      if (sale.soldAt.hour > close) close = sale.soldAt.hour;
    }
    final daily = period != Period.today;
    final summary = SalesSummary._([
      if (daily)
        for (var i = period.days - 1; i >= 0; i--) _day(_before(now, i), period)
      else
        for (var hour = open; hour <= close; hour++)
          Slot('$hour', 'Pukul ${'$hour'.padLeft(2, '0')}.00'),
    ]);

    final methods = <String, Share>{};
    final products = <String, Share>{};
    for (final sale in inside) {
      final receipt = sale.receipt;
      final slot = daily
          ? _daysBetween(start, sale.soldAt)
          : sale.soldAt.hour - open;
      summary
        ..slots[slot].amount += receipt.total
        ..total += receipt.total
        ..count += 1;
      methods.putIfAbsent(receipt.method, () => Share(receipt.method))
        ..count += 1
        ..amount += receipt.total;
      for (final line in receipt.lines) {
        summary.items += line.qty;
        products.putIfAbsent(line.name, () => Share(line.name))
          ..count += line.qty
          ..amount += line.price * line.qty - line.discount;
      }
    }
    summary
      ..methods = (methods.values.toList()
        ..sort((a, b) => b.amount.compareTo(a.amount)))
      ..products = (products.values.toList()
        ..sort(
          (a, b) => a.count == b.count
              ? b.amount.compareTo(a.amount)
              : b.count.compareTo(a.count),
        ));

    // Up to the same moment, so a morning is not held against a whole day.
    // The phone keeps 30 days, which leaves nothing to hold a month against.
    if (period != Period.month) {
      final from = _before(start, period.days);
      final until = _before(now, period.days);
      for (final sale in sales) {
        if (!sale.soldAt.isBefore(from) && !sale.soldAt.isAfter(until)) {
          summary.previous += sale.receipt.total;
        }
      }
    }
    return summary;
  }

  final List<Slot> slots;
  int total = 0;
  int count = 0;
  int items = 0;

  /// The same stretch of time just before this one; 0 when there is nothing to compare.
  int previous = 0;
  List<Share> methods = [];

  /// Most sold first.
  List<Share> products = [];

  int get average => count == 0 ? 0 : (total / count).round();

  /// Percent more or less than [previous].
  int? get change =>
      previous == 0 ? null : ((total - previous) * 100 / previous).round();

  int get peak {
    var best = 0;
    for (var i = 1; i < slots.length; i++) {
      if (slots[i].amount > slots[best].amount) best = i;
    }
    return best;
  }

  static Slot _day(DateTime day, Period period) {
    final weekday = _weekdays[day.weekday - 1];
    final date = '${day.day}/${day.month}';
    return Slot(period == Period.week ? weekday : date, '$weekday $date');
  }
}

DateTime _before(DateTime time, int days) => DateTime(
  time.year,
  time.month,
  time.day - days,
  time.hour,
  time.minute,
  time.second,
);

int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
