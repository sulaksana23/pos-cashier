class ModifierOption {
  ModifierOption(this.id, this.name, this.price);
  ModifierOption.fromJson(Map<String, dynamic> json)
    : this(json['id'] as int, json['name'] as String, json['price'] as int);

  final int id;
  final String name;
  final int price;
}

class ModifierGroup {
  ModifierGroup({
    required this.name,
    required this.isMultiple,
    required this.isRequired,
    required this.options,
  });
  ModifierGroup.fromJson(Map<String, dynamic> json)
    : this(
        name: json['name'] as String,
        isMultiple: json['is_multiple'] as bool,
        isRequired: json['is_required'] as bool,
        options: _list(json['options'], ModifierOption.fromJson),
      );

  final String name;
  final bool isMultiple;
  final bool isRequired;
  final List<ModifierOption> options;
}

/// A pack size of a product, such as a box of 12.
class ProductUnit {
  ProductUnit(this.id, this.name, this.qty, this.price, [this.barcode]);
  ProductUnit.fromJson(Map<String, dynamic> json)
    : this(
        json['id'] as int,
        json['name'] as String,
        json['qty'] as int,
        json['price'] as int,
        json['barcode'] as String?,
      );

  final int id;
  final String name;
  final int qty;
  final int price;
  final String? barcode;
}

class Product {
  Product({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
    this.sku = '',
    this.category,
    this.image,
    this.barcode,
    this.wholesaleMinQty,
    this.wholesalePrice,
    this.hasExpired = false,
    this.modifierGroups = const [],
    this.units = const [],
  });
  Product.fromJson(Map<String, dynamic> json)
    : this(
        id: json['id'] as int,
        name: json['name'] as String,
        price: json['price'] as int,
        stock: json['stock'] as int,
        sku: json['sku'] as String,
        category: json['category'] as String?,
        image: json['image'] as String?,
        barcode: json['barcode'] as String?,
        wholesaleMinQty: json['wholesale_min_qty'] as int?,
        wholesalePrice: json['wholesale_price'] as int?,
        hasExpired: json['has_expired'] as bool,
        modifierGroups: _list(json['modifier_groups'], ModifierGroup.fromJson),
        units: _list(json['units'], ProductUnit.fromJson),
      );

  final int id;
  final String name;
  final int price;

  /// Stock on the server when the catalog was fetched.
  final int stock;
  final String sku;
  final String? category;
  final String? image;
  final String? barcode;
  final int? wholesaleMinQty;
  final int? wholesalePrice;
  final bool hasExpired;
  final List<ModifierGroup> modifierGroups;
  final List<ProductUnit> units;
}

class Promotion {
  Promotion({
    required this.name,
    required this.kind,
    this.productId,
    this.category,
    this.buyQty = 0,
    this.freeQty = 0,
    this.percent = 0,
  });
  Promotion.fromJson(Map<String, dynamic> json)
    : this(
        name: json['name'] as String,
        kind: json['kind'] as String,
        productId: json['product_id'] as int?,
        category: json['category'] as String?,
        buyQty: json['buy_qty'] as int,
        freeQty: json['free_qty'] as int,
        percent: json['percent'] as int,
      );

  final String name;
  final String kind;
  final int? productId;
  final String? category;
  final int buyQty;
  final int freeQty;
  final int percent;
}

/// Everything the server sends for selling, kept on the phone.
class Catalog {
  Catalog({
    required this.sessionKey,
    required this.userId,
    required this.userName,
    this.role = 'kasir',
    required this.storeName,
    this.branch = '',
    this.address = '',
    this.phone = '',
    this.servesTables = false,
    this.tables = const [],
    this.taxRate = 0,
    this.cashRounding = 0,
    this.maxDiscount = 100,
    this.needsShift = false,
    this.promotions = const [],
    this.products = const [],
  });

  factory Catalog.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>;
    final store = json['store'] as Map<String, dynamic>;
    return Catalog(
      sessionKey: json['session_key'] as String,
      userId: user['id'] as int,
      userName: user['name'] as String,
      role: user['role'] as String,
      storeName: store['name'] as String,
      branch: store['branch'] as String,
      address: store['address'] as String,
      phone: store['phone'] as String,
      servesTables: store['serves_tables'] as bool,
      tables: (json['tables'] as List).cast<String>(),
      taxRate: (json['tax_rate'] as num).toDouble(),
      cashRounding: json['cash_rounding'] as int,
      maxDiscount: json['max_discount'] as int,
      needsShift: json['needs_shift'] as bool,
      promotions: _list(json['promotions'], Promotion.fromJson),
      products: _list(json['products'], Product.fromJson),
    );
  }

  /// The user and branch these prices and this stock belong to.
  final String sessionKey;
  final int userId;
  final String userName;
  final String role;
  final String storeName;
  final String branch;
  final String address;
  final String phone;
  final bool servesTables;
  final List<String> tables;
  final double taxRate;
  final int cashRounding;
  final int maxDiscount;
  final bool needsShift;
  final List<Promotion> promotions;
  final List<Product> products;

  bool get seesSales => role == 'admin' || role == 'superadmin';

  late final Map<int, Product> byId = {for (final p in products) p.id: p};
  late final List<String> categories =
      products.map((p) => p.category).nonNulls.toSet().toList()..sort();
}

List<T> _list<T>(Object? json, T Function(Map<String, dynamic>) read) => [
  for (final item in json! as List) read(item as Map<String, dynamic>),
];
