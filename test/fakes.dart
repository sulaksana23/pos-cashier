import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pos_kasir/app_state.dart';
import 'package:pos_kasir/data/local_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MemoryVault implements TokenVault {
  String? token;

  @override
  Future<String?> read() async => token;

  @override
  Future<void> write(String? token) async => this.token = token;
}

/// Stands in for the POS server, recording each sale once by its `client_id`.
class FakeServer {
  bool up = true;

  /// Records the sale, but the answer gets lost on the way back.
  bool dropsAnswers = false;
  int stock = 10;
  int userId = 1;
  String role = 'kasir';
  int catalogs = 0;

  /// Catalogs answered with "nothing changed".
  int unchanged = 0;
  http.Response? refuse;
  final Map<String, Map<String, dynamic>> recorded = {};
  final List<Map<String, dynamic>> received = [];

  late final http.Client client = MockClient(_answer);

  Future<http.Response> _answer(http.Request request) async {
    if (!up) throw const SocketException('down');
    switch ('${request.method} ${request.url.path}') {
      case 'POST /api/tokens':
        return _json({'token': 'pos_x'});
      case 'DELETE /api/tokens/current':
        return http.Response('', 204);
      case 'GET /api/catalog':
        catalogs++;
        final catalog = _json(_catalog());
        final tag = '"${catalog.body.hashCode}"';
        if (request.headers['if-none-match'] == tag) {
          unchanged++;
          return http.Response('', 304);
        }
        return http.Response(catalog.body, 200, headers: {'etag': tag});
      case 'POST /api/sales':
        final sale = jsonDecode(request.body) as Map<String, dynamic>;
        received.add(sale);
        if (refuse case final refusal?) return refusal;
        final id = sale['client_id'] as String;
        if (!recorded.containsKey(id)) {
          recorded[id] = sale;
          for (final item in sale['items'] as List) {
            stock -= (item as Map<String, dynamic>)['qty'] as int;
          }
        }
        if (dropsAnswers) throw const SocketException('lost');
        final total = sale['expected_total'] as int;
        return _json({
          'receipt_no': 'TRX-${recorded.keys.toList().indexOf(id) + 1}',
          'items': <Object>[],
          'subtotal': total,
          'discount': 0,
          'tax': 0,
          'total': total,
          'cash': total,
          'change': 0,
        });
    }
    return _json({'message': 'Tidak ada'}, 404);
  }

  Map<String, dynamic> _catalog() => {
    'session_key': '$userId-1',
    'user': {'id': userId, 'name': 'Sari', 'role': role},
    'store': {
      'name': 'Toko Uji',
      'branch': 'Pusat',
      'address': '',
      'phone': '',
      'serves_tables': false,
    },
    'tables': <String>[],
    'tax_rate': 0.0,
    'cash_rounding': 0,
    'max_discount': 100,
    'needs_shift': false,
    'promotions': <Object>[],
    'products': [
      {
        'id': 7,
        'sku': 'KP-1',
        'name': 'Kopi',
        'category': 'Minuman',
        'image': null,
        'barcode': '899',
        'price': 10000,
        'wholesale_min_qty': null,
        'wholesale_price': null,
        'stock': stock,
        'has_expired': false,
        'modifier_groups': <Object>[],
        'units': <Object>[],
      },
    ],
  };
}

http.Response _json(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

http.Response refusal(String field, String message) => _json({
  'message': message,
  'errors': {
    field: [message],
  },
}, 422);

http.Response unauthenticated() => _json({'message': 'Unauthenticated.'}, 401);

Future<LocalStore> openStore([String path = inMemoryDatabasePath]) =>
    LocalStore.open(databaseFactoryFfiNoIsolate, path);
