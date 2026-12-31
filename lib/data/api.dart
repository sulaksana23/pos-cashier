import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// The server gave no usable answer; trying again later may work.
class Unreachable implements Exception {}

/// The token no longer works, so the cashier has to sign in again.
class SignedOut implements Exception {}

/// The server answered no.
class Refused implements Exception {
  Refused(this.message, [this.fields = const {}]);

  final String message;
  final Set<String> fields;

  /// Opening or closing a shift solves it; nothing is wrong with the sale itself.
  bool get needsShift => fields.contains('shift');
}

class Api {
  Api(this._client);

  final http.Client _client;

  String server = '';
  String? token;

  Future<String> signIn(String email, String password) async {
    final answer = await _send('POST', '/api/tokens', {
      'email': email,
      'password': password,
      'device_name': 'Android',
    });
    return answer['token'] as String;
  }

  Future<void> signOut() => _send('DELETE', '/api/tokens/current');

  /// The catalog with its tag, or null when it is still the one [tag] came with.
  Future<({Map<String, dynamic> json, String? tag})?> catalog([
    String? tag,
  ]) async {
    const path = '/api/catalog';
    final response = await _request(
      'GET',
      path,
      headers: {'if-none-match': ?tag},
    );
    if (tag != null && response.statusCode == 304) return null;
    return (json: _read(response, path), tag: response.headers['etag']);
  }

  Future<Map<String, dynamic>> sell(Map<String, dynamic> sale) async {
    final answer = await _send('POST', '/api/sales', sale);
    if (answer['receipt_no'] is! String) throw Unreachable();
    return answer;
  }

  Future<Map<String, dynamic>?> shift() async =>
      (await _send('GET', '/api/shifts/current'))['shift']
          as Map<String, dynamic>?;

  Future<void> openShift(int openingCash) =>
      _send('POST', '/api/shifts', {'opening_cash': openingCash});

  /// How much the drawer is over, or short when below zero.
  Future<int> closeShift(int id, int countedCash) async =>
      (await _send('POST', '/api/shifts/$id/close', {
            'counted_cash': countedCash,
          }))['difference']
          as int;

  Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async => _read(await _request(method, path, body: body), path);

  Future<http.Response> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String> headers = const {},
  }) async {
    final request = http.Request(method, Uri.parse('$server$path'))
      // Following a redirect could hand the token to another host.
      ..followRedirects = false
      ..headers.addAll({'accept': 'application/json', ...headers});
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw Unreachable();
    } on SocketException {
      throw Unreachable();
    } on HandshakeException {
      throw Unreachable();
    } on http.ClientException {
      throw Unreachable();
    }
  }

  Map<String, dynamic> _read(http.Response response, String path) {
    final status = response.statusCode;
    if (status == 204) return {};

    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      // A Wi-Fi login page or a proxy answered instead of the shop's server.
      throw Unreachable();
    }
    if (json is! Map<String, dynamic>) throw Unreachable();

    if (status == 200 || status == 201) return json;
    if (status == 401 && token != null) throw SignedOut();
    if (status == 429 && path != '/api/tokens') throw Unreachable();
    if (status < 400 || status >= 500) throw Unreachable();

    final errors = json['errors'];
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      throw Refused(
        errors.values.expand((e) => e is List ? e : [e]).join('\n'),
        errors.keys.toSet(),
      );
    }
    throw Refused(json['message']?.toString() ?? 'Server menolak ($status).');
  }
}

/// Turns what was typed into a server address, or throws a [FormatException] with the reason.
/// Passwords only travel unencrypted inside the shop's own network.
String serverAddress(String typed) {
  var text = typed.trim();
  while (text.endsWith('/')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.isEmpty) throw const FormatException('Isi alamat server dulu.');

  if (!text.contains('://')) {
    final host = Uri.tryParse('http://$text')?.host ?? '';
    text = '${_isLocal(host) ? 'http' : 'https'}://$text';
  }

  final uri = Uri.tryParse(text);
  if (uri == null ||
      uri.host.isEmpty ||
      !const {'http', 'https'}.contains(uri.scheme)) {
    throw const FormatException('Alamat server tidak dikenali.');
  }
  if (uri.scheme == 'http' && !_isLocal(uri.host)) {
    throw const FormatException('Pakai https:// untuk server di internet.');
  }

  return uri.origin;
}

bool _isLocal(String host) {
  if (host == 'localhost' || host.endsWith('.local')) return true;
  final List<int> address;
  try {
    address = Uri.parseIPv4Address(host);
  } on FormatException {
    return false;
  }
  final [a, b, _, _] = address;
  return a == 127 ||
      a == 10 ||
      (a == 192 && b == 168) ||
      (a == 172 && b >= 16 && b < 32);
}
