import 'dart:convert';

/// Where a sale kept on this phone stands with the server.
enum SaleStatus {
  /// Being sent right now, straight from the checkout.
  sending,

  /// Waiting for the server to be reachable.
  pending,

  /// Turned down by the server; waits for the cashier.
  refused,

  /// Recorded by the server.
  synced,
}

class ReceiptLine {
  ReceiptLine(this.name, this.qty, this.price, this.discount, this.detail);
  ReceiptLine.fromJson(Map<String, dynamic> json)
    : this(
        json['name'] as String,
        json['qty'] as int,
        json['price'] as int,
        json['discount'] as int,
        json['detail'] as String,
      );

  final String name;
  final int qty;
  final int price;
  final int discount;

  /// Options and the note.
  final String detail;

  Map<String, dynamic> toJson() => {
    'name': name,
    'qty': qty,
    'price': price,
    'discount': discount,
    'detail': detail,
  };
}

class Receipt {
  Receipt({
    required this.number,
    required this.store,
    required this.cashier,
    required this.order,
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.total,
    required this.paid,
    required this.change,
    required this.method,
  });
  Receipt.fromJson(Map<String, dynamic> json)
    : this(
        number: json['number'] as String,
        store: (json['store'] as List).cast<String>(),
        cashier: json['cashier'] as String,
        order: json['order'] as String,
        lines: [
          for (final line in json['lines'] as List)
            ReceiptLine.fromJson(line as Map<String, dynamic>),
        ],
        subtotal: json['subtotal'] as int,
        discount: json['discount'] as int,
        tax: json['tax'] as int,
        total: json['total'] as int,
        paid: json['paid'] as int,
        change: json['change'] as int,
        method: json['method'] as String,
      );

  final String number;

  /// Name, address and phone, as far as they are filled in.
  final List<String> store;
  final String cashier;
  final String order;
  final List<ReceiptLine> lines;
  final int subtotal;
  final int discount;
  final int tax;
  final int total;
  final int paid;
  final int change;
  final String method;

  /// This receipt with the number and amounts the server recorded.
  Receipt confirmedBy(Map<String, dynamic> answer) => Receipt(
    number: answer['receipt_no'] as String,
    store: store,
    cashier: cashier,
    order: order,
    lines: [
      for (final item in (answer['items'] as List).cast<Map<String, dynamic>>())
        ReceiptLine(
          item['name'] as String,
          item['qty'] as int,
          item['price'] as int,
          item['discount'] as int,
          [item['modifiers'], item['note']].nonNulls.join(', '),
        ),
    ],
    subtotal: answer['subtotal'] as int,
    discount: answer['discount'] as int,
    tax: answer['tax'] as int,
    total: answer['total'] as int,
    paid: answer['cash'] as int,
    change: answer['change'] as int,
    method: method,
  );

  Map<String, dynamic> toJson() => {
    'number': number,
    'store': store,
    'cashier': cashier,
    'order': order,
    'lines': [for (final line in lines) line.toJson()],
    'subtotal': subtotal,
    'discount': discount,
    'tax': tax,
    'total': total,
    'paid': paid,
    'change': change,
    'method': method,
  };
}

class StoredSale {
  StoredSale({
    required this.clientId,
    required this.account,
    required this.payload,
    required this.taken,
    required this.receipt,
    required this.soldAt,
    this.status = SaleStatus.sending,
    this.error,
    this.syncedAt,
  });
  StoredSale.fromRow(Map<String, Object?> row)
    : this(
        clientId: row['client_id']! as String,
        account: row['account']! as String,
        payload: jsonDecode(row['payload']! as String) as Map<String, dynamic>,
        taken: (jsonDecode(row['taken']! as String) as Map<String, dynamic>)
            .map((id, qty) => MapEntry(int.parse(id), qty as int)),
        receipt: Receipt.fromJson(
          jsonDecode(row['receipt']! as String) as Map<String, dynamic>,
        ),
        soldAt: DateTime.fromMillisecondsSinceEpoch(row['sold_at']! as int),
        status: SaleStatus.values.byName(row['status']! as String),
        error: row['error'] as String?,
        syncedAt: row['synced_at'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(row['synced_at']! as int),
      );

  /// The phone's own name for this sale; the server records each name once.
  final String clientId;

  /// The server and user it was sold under.
  final String account;
  final Map<String, dynamic> payload;

  /// Base units taken out of stock, by product id.
  final Map<int, int> taken;
  final Receipt receipt;
  final DateTime soldAt;
  final SaleStatus status;
  final String? error;
  final DateTime? syncedAt;

  StoredSale copyWith({
    required SaleStatus status,
    String? error,
    Receipt? receipt,
    DateTime? syncedAt,
  }) => StoredSale(
    clientId: clientId,
    account: account,
    payload: payload,
    taken: taken,
    receipt: receipt ?? this.receipt,
    soldAt: soldAt,
    status: status,
    error: error,
    syncedAt: syncedAt ?? this.syncedAt,
  );

  Map<String, Object?> toRow() => {
    'client_id': clientId,
    'account': account,
    'payload': jsonEncode(payload),
    'taken': jsonEncode(taken.map((id, qty) => MapEntry('$id', qty))),
    'receipt': jsonEncode(receipt.toJson()),
    'sold_at': soldAt.millisecondsSinceEpoch,
    'status': status.name,
    'error': error,
    'synced_at': syncedAt?.millisecondsSinceEpoch,
  };
}
