import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app_state.dart';
import 'data/api.dart';
import 'data/image_store.dart';
import 'data/local_store.dart';
import 'screens/home_screen.dart';
import 'screens/intro_screen.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';
import 'theme.dart';
import 'widgets/motion.dart';

void main() => runApp(const SplashGate(load: _open));

Future<Widget> _open() async {
  final store = await LocalStore.open(
    databaseFactory,
    join(await getDatabasesPath(), 'pos_kasir.db'),
  );
  final state = AppState(
    Api(http.Client()),
    store,
    SecureVault(),
    images: ImageStore(
      http.Client(),
      Directory(join((await getApplicationCacheDirectory()).path, 'gambar')),
    ),
  );
  await state.start();
  return PosApp(state);
}

class SecureVault implements TokenVault {
  static const _storage = FlutterSecureStorage();
  static const _key = 'token';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String? token) => _storage.write(key: _key, value: token);
}

class PosApp extends StatefulWidget {
  const PosApp(this.state, {super.key});

  final AppState state;

  @override
  State<PosApp> createState() => _PosAppState();
}

class _PosAppState extends State<PosApp> {
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _resume, onPause: _pause);
    _resume();
  }

  void _resume() {
    _timer?.cancel();
    unawaited(widget.state.sync());
    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(widget.state.sync()),
    );
  }

  void _pause() => _timer?.cancel();

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'POS Kasir',
    debugShowCheckedModeBanner: false,
    theme: posTheme,
    // Lists also drag with a mouse, for the browser and the emulator.
    scrollBehavior: const MaterialScrollBehavior().copyWith(
      dragDevices: PointerDeviceKind.values.toSet(),
    ),
    home: ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) => !widget.state.introSeen
          ? IntroScreen(onDone: widget.state.finishIntro)
          : widget.state.catalog == null
          ? LoginScreen(widget.state)
          : Appear(rise: 0, child: HomeScreen(widget.state)),
    ),
  );
}
