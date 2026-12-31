import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'data/api.dart';
import 'data/catalog.dart';
import 'data/image_store.dart';
import 'data/local_store.dart';
import 'data/sale.dart';
import 'logic/cart.dart';

/// Keeps the sign-in token; the app uses the phone's encrypted storage.
abstract interface class TokenVault {
  Future<String?> read();
  Future<void> write(String? token);
}

const paymentMethods = {
  'cash': 'Tunai',
  'qris': 'QRIS',
  'transfer': 'Transfer',
  'card': 'Kartu',
};

const orderTypes = {
  'dine_in': 'Makan di tempat',
  'takeaway': 'Bawa pulang',
  'delivery': 'Diantar',
};

/// What the cashier fills in about the sale besides its items.
class Order {
  String type = 'dine_in';
  String? table;
  String customerName = '';
  int discount = 0;
}

class Checkout {
  Checkout({required this.method, required this.paid});

  final String method;
  final int paid;
}

class AppState extends ChangeNotifier {
  AppState(this._api, this._store, this._vault, {this.images});

  final Api _api;
  final LocalStore _store;
  final TokenVault _vault;
  final ImageStore? images;

  Catalog? catalog;
  DateTime? _catalogAt;

  /// The server's mark for this very [catalog], to ask only for a newer one.
  String? _catalogTag;
  List<CartLine> cart = [];
  Order order = Order();
  List<StoredSale> _sales = [];

  // Worked out from a month of sales, so kept until those change.
  Map<int, int>? _uncountedStock;
  List<int>? _mostSold;
  List<StoredSale>? _waiting;

  /// Products as a list instead of picture cards.
  bool listLayout = false;

  /// The introduction shows until it has been finished or skipped once.
  bool introSeen = false;

  /// Who signed in last, so only the password is left to type.
  String lastEmail = '';

  bool online = true;
  bool syncing = false;

  /// The token stopped working; selling goes on, sending waits for a new sign-in.
  bool signedOut = false;
  bool _disposed = false;

  String get server => _api.server;
  String get _account => '${_api.server}|${catalog?.userId}';

  DateTime? get catalogAt => _catalogAt;
  set catalogAt(DateTime? at) {
    _catalogAt = at;
    _uncountedStock = null;
  }

  /// Replaced as a whole on every change, never edited in place.
  List<StoredSale> get sales => _sales;
  set sales(List<StoredSale> sales) {
    _sales = List.unmodifiable(sales);
    _uncountedStock = null;
    _mostSold = null;
    _waiting = null;
  }

  List<StoredSale> get waiting => _waiting ??= [
    for (final sale in sales)
      if (sale.status != SaleStatus.synced) sale,
  ];

  /// Taken out of stock by this phone since the catalog came in, by product id.
  Map<int, int> get _uncounted {
    if (_uncountedStock case final known?) return known;
    final taken = <int, int>{};
    for (final sale in sales) {
      final counted =
          sale.status == SaleStatus.synced &&
          (sale.syncedAt?.isBefore(catalogAt!) ?? true);
      if (!counted) _addTaken(taken, sale);
    }
    return _uncountedStock = taken;
  }

  static void _addTaken(Map<int, int> sums, StoredSale sale) {
    for (final MapEntry(key: id, value: qty) in sale.taken.entries) {
      sums.update(id, (sum) => sum + qty, ifAbsent: () => qty);
    }
  }

  Future<void> start() async {
    lastEmail = await _store.read('email') ?? '';
    _api
      ..server = await _store.read('server') ?? ''
      ..token = await _vault.read();
    listLayout = await _store.read('layout') == 'list';
    introSeen = await _store.read('intro') != null;
    final saved = await _store.read('catalog');
    if (saved != null) {
      final entry = jsonDecode(saved) as Map<String, dynamic>;
      catalog = Catalog.fromJson(entry['catalog'] as Map<String, dynamic>);
      catalogAt = DateTime.parse(entry['at'] as String);
      sales = await _store.sales(_account);
      signedOut = _api.token == null;
    }
    _changed();
  }

  Future<void> signIn(String address, String email, String password) async {
    final previous = (_api.server, _api.token);
    _api
      ..server = serverAddress(address)
      ..token = null;
    try {
      _api.token = await _api.signIn(email.trim(), password);
      final account = catalog == null
          ? null
          : '${previous.$1}|${catalog!.userId}';
      await _fetchCatalog();
      if (account != _account) _emptyCart();
    } on Exception {
      _api
        ..server = previous.$1
        ..token = previous.$2;
      rethrow;
    }

    await _vault.write(_api.token);
    await _store.write('server', _api.server);
    lastEmail = email.trim();
    await _store.write('email', lastEmail);
    sales = await _store.sales(_account);
    signedOut = false;
    _changed();
    unawaited(sync());
  }

  /// Sales that aren't sent yet stay on the phone until the same cashier signs in again.
  Future<void> signOut() async {
    try {
      if (_api.token != null) await _api.signOut();
    } on Exception {
      // The token also expires by itself.
    }
    _api.token = null;
    await _vault.write(null);
    await _store.forget('catalog');
    catalog = null;
    catalogAt = null;
    _catalogTag = null;
    _emptyCart();
    sales = [];
    signedOut = false;
    _changed();
  }

  Future<void> _fetchCatalog({String? tag}) async {
    // Taken before asking: a sale recorded meanwhile may be missing from the answer.
    final at = DateTime.now();
    final answer = await _api.catalog(tag);
    if (answer == null) {
      if (tag == _catalogTag) catalogAt = at;
      return;
    }
    final json = answer.json;
    final fresh = Catalog.fromJson(json);
    await _store.write(
      'catalog',
      jsonEncode({'at': at.toIso8601String(), 'catalog': json}),
    );
    catalog = fresh;
    catalogAt = at;
    _catalogTag = answer.tag;
    if (!fresh.tables.contains(order.table)) order.table = null;

    // The cart follows the new prices; what is no longer sold drops out.
    cart = [for (final line in cart) ?_renewed(line, fresh)];
  }

  CartLine? _renewed(CartLine line, Catalog fresh) {
    final product = fresh.byId[line.product.id];
    if (product == null) return null;

    final unit = line.unit == null
        ? null
        : product.units.where((u) => u.id == line.unit!.id).firstOrNull;
    if (line.unit != null && unit == null) return null;

    final options = {
      for (final group in product.modifierGroups)
        for (final option in group.options) option.id: option,
    };
    if (line.options.any((o) => !options.containsKey(o.id))) return null;

    return CartLine(
      product: product,
      unit: unit,
      options: [for (final o in line.options) options[o.id]!],
      note: line.note,
      qty: line.qty,
    );
  }

  /// Stock once the sales this phone made since the catalog came in are taken out.
  int stockOf(Product product) => product.stock - (_uncounted[product.id] ?? 0);

  int leftFor(Product product) =>
      stockOf(product) -
      cart
          .where((line) => line.product.id == product.id)
          .fold(0, (sum, line) => sum + line.baseQty);

  /// Adds a line, or false when the stock can't cover it.
  bool add(CartLine line) {
    if (leftFor(line.product) < line.baseQty) return false;

    final same = cart.where((other) => other.matches(line)).firstOrNull;
    if (same == null) {
      cart.add(line);
    } else {
      same.qty += line.qty;
    }
    _changed();
    return true;
  }

  bool setQty(CartLine line, int qty) {
    if (qty <= 0) {
      cart.remove(line);
    } else {
      final more = (qty - line.qty) * (line.unit?.qty ?? 1);
      if (qty > 999 || (more > 0 && leftFor(line.product) < more)) return false;
      line.qty = qty;
    }
    _changed();
    return true;
  }

  void setNote(CartLine line, String note) {
    final edited = CartLine(
      product: line.product,
      unit: line.unit,
      options: line.options,
      note: note.trim(),
      qty: line.qty,
    );
    final same = cart
        .where((other) => other != line && other.matches(edited))
        .firstOrNull;
    if (same == null) {
      line.note = edited.note;
    } else {
      same.qty += line.qty;
      cart.remove(line);
    }
    _changed();
  }

  void finishIntro() {
    introSeen = true;
    unawaited(_store.write('intro', 'seen'));
    _changed();
  }

  void toggleLayout() {
    listLayout = !listLayout;
    unawaited(_store.write('layout', listLayout ? 'list' : 'grid'));
    _changed();
  }

  void editOrder(void Function(Order order) edit) {
    edit(order);
    _changed();
  }

  void clearCart() {
    _emptyCart();
    _changed();
  }

  void _emptyCart() {
    cart = [];
    order = Order();
  }

  /// Products sold on this phone in the last 30 days, most sold first.
  List<Product> bestSellers() {
    final ids = _mostSold ??= _rankSold();
    return [for (final id in ids) ?catalog!.byId[id]].take(12).toList();
  }

  List<int> _rankSold() {
    final sold = <int, int>{};
    for (final sale in sales) {
      _addTaken(sold, sale);
    }
    return sold.keys.toList()..sort((a, b) => sold[b]!.compareTo(sold[a]!));
  }

  int inCart(Product product) => cart
      .where((line) => line.product.id == product.id)
      .fold(0, (sum, line) => sum + line.qty);

  /// Finishes the sale: recorded by the server when it answers, kept on the phone when it
  /// doesn't. Throws [Refused] when the server turns it down, leaving the cart as it was.
  Future<StoredSale> checkout(Checkout checkout) async {
    final catalog = this.catalog!;
    final totals = Totals.of(
      cart,
      catalog,
      cash: checkout.method == 'cash',
      discount: order.discount,
    );
    if (totals.overLimit(catalog.maxDiscount)) {
      throw Refused(
        'Diskon paling banyak ${catalog.maxDiscount}% dari subtotal.',
      );
    }
    final paid = checkout.method == 'cash' ? checkout.paid : totals.total;
    if (paid < totals.total) throw Refused('Uang yang diterima masih kurang.');

    final draft = _draft(checkout, totals, paid);
    await _store.save(draft);

    var sale = draft.copyWith(status: SaleStatus.pending);
    var sendLater = true;
    if (!signedOut) {
      try {
        final answer = await _api.sell(draft.payload);
        sendLater = false;
        online = true;
        sale = draft.copyWith(
          status: SaleStatus.synced,
          receipt: draft.receipt.confirmedBy(answer),
          syncedAt: DateTime.now(),
        );
      } on Refused {
        await _store.delete(draft.clientId);
        unawaited(sync());
        rethrow;
      } on SignedOut {
        signedOut = true;
      } on Unreachable {
        online = false;
      }
    }

    await _store.save(sale);
    sales = [sale, ...sales];
    _emptyCart();
    _changed();
    if (!sendLater) unawaited(refresh());
    return sale;
  }

  StoredSale _draft(Checkout checkout, Totals totals, int paid) {
    final catalog = this.catalog!;
    final random = Random.secure();
    final clientId = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    final taken = <int, int>{};
    for (final line in cart) {
      taken.update(
        line.product.id,
        (qty) => qty + line.baseQty,
        ifAbsent: () => line.baseQty,
      );
    }
    final customer = order.customerName.trim();
    final orderType = catalog.servesTables ? order.type : 'takeaway';
    final table = orderType == 'dine_in' ? order.table : null;

    return StoredSale(
      clientId: clientId,
      account: _account,
      soldAt: DateTime.now(),
      taken: taken,
      payload: {
        'client_id': clientId,
        'session_key': catalog.sessionKey,
        'expected_total': totals.total,
        'items': [
          for (final line in cart)
            {
              'product_id': line.product.id,
              'qty': line.qty,
              'note': line.note.isEmpty ? null : line.note,
              'modifier_ids': line.modifierIds,
              'unit_id': line.unit?.id,
            },
        ],
        // A payment line needs an amount, so a sale that is entirely free is sent without one.
        if (paid > 0)
          'payments': [
            {'method': checkout.method, 'amount': paid},
          ]
        else ...{
          'payment_method': checkout.method,
          'cash': 0,
        },
        'discount': totals.manualDiscount,
        'tax_rate': catalog.taxRate,
        'order_type': orderType,
        'table_number': table,
        'customer_name': customer.isEmpty ? null : customer,
      },
      receipt: Receipt(
        number: 'OFF-${clientId.substring(0, 8).toUpperCase()}',
        store: [
          catalog.storeName,
          catalog.address,
          catalog.phone,
        ].where((text) => text.isNotEmpty).toList(),
        cashier: catalog.userName,
        order: [
          if (catalog.servesTables) orderTypes[orderType]!,
          if (table != null) 'Meja $table',
          if (customer.isNotEmpty) customer,
        ].join(', '),
        lines: [
          for (final line in totals.lines)
            ReceiptLine(
              line.line.name,
              line.line.qty,
              line.price,
              line.discount,
              [
                line.line.optionLabel,
                line.line.note,
              ].where((text) => text.isNotEmpty).join(', '),
            ),
        ],
        subtotal: totals.subtotal,
        discount: totals.discount + totals.rounding,
        tax: totals.tax,
        total: totals.total,
        paid: paid,
        change: paid - totals.total,
        method: paymentMethods[checkout.method]!,
      ),
    );
  }

  /// Sends the waiting sales, oldest first, then fetches fresh prices and stock.
  Future<void> sync({bool retryRefused = false}) async {
    if (syncing || catalog == null || signedOut) return;
    syncing = true;
    _changed();

    try {
      final account = _account;
      final queue = sales.reversed
          .where(
            (sale) =>
                sale.status == SaleStatus.pending ||
                (retryRefused && sale.status == SaleStatus.refused),
          )
          .toList();

      for (final sale in queue) {
        if (account != _account || catalog == null) return;
        if (!sales.any((s) => s.clientId == sale.clientId)) continue;
        await _send(sale);
      }

      if (account == _account && catalog != null) {
        // After own sales the whole catalog is saved again, so the phone also knows
        // after a restart that they are counted in its stock.
        await _fetchCatalog(tag: _uncounted.isEmpty ? _catalogTag : null);
      }
      online = true;
    } on Unreachable {
      online = false;
    } on SignedOut {
      signedOut = true;
    } on Refused {
      // Only the catalog can get here; the next round asks again.
    } finally {
      syncing = false;
      _changed();
    }
  }

  Future<void> _send(StoredSale sale) async {
    StoredSale result;
    try {
      final answer = await _api.sell({
        ...sale.payload,
        // Marks it as already sold, so the server keeps its time and its printed total.
        'sold_at': sale.soldAt.toUtc().toIso8601String(),
      });
      result = sale.copyWith(
        status: SaleStatus.synced,
        receipt: sale.receipt.confirmedBy(answer),
        syncedAt: DateTime.now(),
      );
    } on Refused catch (refused) {
      result = sale.copyWith(
        status: refused.needsShift ? SaleStatus.pending : SaleStatus.refused,
        error: refused.message,
      );
    }

    await _store.save(result);
    sales = [
      for (final other in sales)
        other.clientId == result.clientId ? result : other,
    ];
    _changed();
  }

  Future<void> refresh() => sync();

  /// Removes a sale the server turned down; it will never be recorded.
  Future<void> discard(StoredSale sale) async {
    await _store.delete(sale.clientId);
    sales = sales.where((other) => other.clientId != sale.clientId).toList();
    _changed();
  }

  Future<Map<String, dynamic>?> shift() => _api.shift();

  Future<void> openShift(int openingCash) async {
    await _api.openShift(openingCash);
    await sync();
  }

  Future<int> closeShift(int id, int countedCash) async {
    // The drawer only adds up once every sale has reached the server.
    await sync();
    if (waiting.isNotEmpty) {
      throw Refused(
        'Masih ada ${waiting.length} penjualan yang belum terkirim. '
        'Kirim atau selesaikan dulu lewat Akun sebelum menutup shift.',
      );
    }
    final difference = await _api.closeShift(id, countedCash);
    await sync();
    return difference;
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
