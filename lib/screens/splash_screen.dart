import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Shows the opening animation while [load] prepares the app, then fades into it.
class SplashGate extends StatefulWidget {
  const SplashGate({super.key, required this.load});

  final Future<Widget> Function() load;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with TickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  /// The last stretch of the counter, run once the app is really ready.
  late final _finish = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );
  Widget? _app;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _entrance.dispose();
    _finish.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    // Together, so the animation never adds to a load that takes longer.
    final entrance = _entrance.forward(from: 0).orCancel;
    entrance.ignore();
    try {
      final app = await widget.load();
      await entrance;
      await _finish.forward(from: 0).orCancel;
      if (mounted) setState(() => _app = app);
    } on TickerCanceled {
      // Closed before it finished.
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    unawaited(_open());
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      child:
          _app ??
          _Splash(
            entrance: _entrance,
            finish: _finish,
            onRetry: _failed ? _retry : null,
          ),
    ),
  );
}

class _Splash extends StatelessWidget {
  const _Splash({
    required this.entrance,
    required this.finish,
    required this.onRetry,
  });

  final Animation<double> entrance;
  final Animation<double> finish;

  /// Set when the app could not be opened.
  final VoidCallback? onRetry;

  Animation<double> _part(double from, double to, Curve curve) =>
      CurvedAnimation(
        parent: entrance,
        curve: Interval(from, to, curve: curve),
      );

  @override
  Widget build(BuildContext context) {
    final roll = _part(0, 0.45, Curves.easeOutCubic);
    final name = _part(0.68, 1, Curves.easeOutCubic);

    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: PosColors.deep,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 170,
                child: AnimatedBuilder(
                  animation: entrance,
                  builder: (context, cart) => Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      for (final (index, color) in const [
                        Color(0xFFFFD28A),
                        PosColors.mist,
                        Color(0xFFFF9E8A),
                      ].indexed)
                        _item(index, color),
                      Transform.translate(
                        offset: Offset(
                          (roll.value - 1) *
                              (MediaQuery.sizeOf(context).width / 2 + 60),
                          0,
                        ),
                        child: cart,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.shopping_cart_outlined,
                    size: 104,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FadeTransition(
                opacity: name,
                child: SlideTransition(
                  position: name.drive(
                    Tween(begin: const Offset(0, 0.4), end: Offset.zero),
                  ),
                  child: Text(
                    'POS Kasir',
                    style: type(26, 700, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 110,
                child: onRetry == null
                    ? _counter()
                    : Column(
                        children: [
                          Text(
                            'Data di HP ini tidak bisa dibuka.',
                            style: type(14, 500, color: Colors.white),
                          ),
                          TextButton(
                            onPressed: onRetry,
                            style: TextButton.styleFrom(
                              foregroundColor: PosColors.foam,
                            ),
                            child: const Text('Coba lagi'),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Counts to 90 with the animation and only reaches 100 when the app is ready.
  Widget _counter() => AnimatedBuilder(
    animation: Listenable.merge([entrance, finish]),
    builder: (context, _) {
      final done = entrance.value * 0.9 + finish.value * 0.1;
      return Column(
        children: [
          SizedBox(
            width: 200,
            child: LinearProgressIndicator(
              value: done,
              minHeight: 4,
              borderRadius: BorderRadius.circular(2),
              color: Colors.white,
              backgroundColor: PosColors.teal,
              semanticsLabel: 'Membuka aplikasi',
            ),
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Text(
              '${(done * 100).round()}%',
              style: type(17, 700, color: Colors.white),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            finish.value > 0 ? 'Siap berjualan' : 'Menyiapkan data kasir',
            style: type(13, 400, color: PosColors.foam),
          ),
        ],
      );
    },
  );

  /// Groceries that drop into the cart once it has stopped.
  Widget _item(int index, Color color) {
    final start = 0.4 + index * 0.1;
    final fall = _part(start, start + 0.22, Curves.bounceOut).value;
    return Transform.translate(
      offset: Offset((index - 1) * 20.0 + 5, -62 - (1 - fall) * 90),
      child: Opacity(
        opacity: _part(start, start + 0.06, Curves.linear).value,
        child: Container(
          width: 17,
          height: const [30.0, 38.0, 24.0][index],
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
