import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'app_state.dart';
import 'data/api.dart';
import 'data/image_store.dart';
import 'data/local_store.dart';
import 'main.dart';
import 'screens/splash_screen.dart';

/// The app in a browser, for trying it out; `tool/web_preview.py` serves it.
void main() => runApp(const SplashGate(load: _open));

Future<Widget> _open() async {
  final store = await LocalStore.open(databaseFactoryFfiWeb, 'pos_kasir.db');
  // The page and the API share one address, so the browser lets them talk.
  await store.write('server', Uri.base.origin);
  final state = AppState(
    Api(http.Client()),
    store,
    SecureVault(),
    images: _BrowserImages(http.Client()),
  );
  await state.start();
  return PosApp(state);
}

/// The browser has its own cache, so nothing is written to files.
class _BrowserImages implements ImageStore {
  _BrowserImages(this._client);

  final http.Client _client;
  final Map<String, Future<Uint8List?>> _loaded = {};

  @override
  Future<Uint8List?> load(String url) => _loaded[url] ??= _load(url);

  Future<Uint8List?> _load(String url) async {
    try {
      final response = await _client.get(Uri.parse(url));
      if (response.statusCode == 200 && isPicture(response.bodyBytes)) {
        return response.bodyBytes;
      }
    } on Exception {
      // Asked again the next time the picture is shown.
    }
    _loaded.remove(url)?.ignore();
    return null;
  }
}
