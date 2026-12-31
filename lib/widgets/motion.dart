import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/money.dart';
import '../theme.dart';

/// Shrinks a little under the finger, so a tap is felt before anything else happens.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: widget.enabled ? (_) => _set(true) : null,
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down ? 0.96 : 1,
      duration: Duration(milliseconds: _down ? 70 : 180),
      curve: Curves.easeOutCubic,
      child: widget.child,
    ),
  );
}

/// An amount that counts to its new value.
class RollingAmount extends StatelessWidget {
  const RollingAmount(this.amount, {super.key, required this.style, this.from});

  final int amount;
  final TextStyle style;

  /// Where to start counting when it first shows; otherwise it is simply there.
  final int? from;

  @override
  Widget build(BuildContext context) => Semantics(
    label: rupiah(amount),
    excludeSemantics: true,
    child: TweenAnimationBuilder(
      tween: IntTween(begin: from ?? amount, end: amount),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (_, value, _) => Text(rupiah(value), style: style),
    ),
  );
}

/// Pops whenever [value] changes: quantities and badges.
class Bump extends StatelessWidget {
  const Bump({super.key, required this.value, required this.child});

  final Object value;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 80),
    switchInCurve: Curves.easeOutBack,
    transitionBuilder: (child, animation) =>
        ScaleTransition(scale: animation, child: child),
    child: KeyedSubtree(key: ValueKey(value), child: child),
  );
}

/// Fades in once, rising a few pixels.
class Appear extends StatelessWidget {
  const Appear({super.key, required this.child, this.rise = 12});

  final Widget child;
  final double rise;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
    builder: (_, value, child) => Opacity(
      opacity: value,
      child: Transform.translate(
        offset: Offset(0, (1 - value) * rise),
        child: child,
      ),
    ),
    child: child,
  );
}

/// Throws a small copy of the product from its card into the cart.
void flyToCart(
  BuildContext context, {
  required Rect from,
  required GlobalKey cart,
  required Widget child,
}) {
  unawaited(HapticFeedback.selectionClick());
  if (MediaQuery.disableAnimationsOf(context)) return;

  // The first item also brings up the cart bar, which is only there after this frame.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!context.mounted) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Flight(
        from: from.center,
        cart: cart,
        onEnd: entry.remove,
        child: child,
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
  });
}

class _Flight extends StatelessWidget {
  const _Flight({
    required this.from,
    required this.cart,
    required this.onEnd,
    required this.child,
  });

  final Offset from;
  final GlobalKey cart;
  final VoidCallback onEnd;
  final Widget child;

  static const _size = 72.0;

  /// Looked up on every frame, because the cart bar may still be sliding in.
  Offset get _to {
    final box = cart.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize
        ? box.localToGlobal(
            // The cart icon at the start of the bar, or the middle of the side panel.
            box.size.height > box.size.width
                ? box.size.center(Offset.zero)
                : Offset(48, box.size.height / 2),
          )
        : from;
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: TweenAnimationBuilder(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 430),
        curve: Curves.easeInOutCubic,
        onEnd: onEnd,
        builder: (_, t, child) {
          final straight = Offset.lerp(from, _to, t)!;
          final at = straight - Offset(0, sin(t * pi) * 60);
          return Stack(
            children: [
              Positioned(
                left: at.dx - _size / 2,
                top: at.dy - _size / 2,
                child: Transform.scale(scale: 1 - t * 0.7, child: child),
              ),
            ],
          );
        },
        child: Container(
          width: _size,
          height: _size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    ),
  );
}

/// A check that draws itself: the sale is done.
class DrawnCheck extends StatelessWidget {
  const DrawnCheck({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween<double>(begin: 0, end: 1),
    duration: const Duration(milliseconds: 650),
    builder: (_, t, _) =>
        CustomPaint(size: Size.square(size), painter: _CheckPainter(t)),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final disc = Curves.easeOutBack.transform((t / 0.5).clamp(0, 1));
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 2 * disc,
      Paint()..color = Colors.white,
    );

    final drawn = Curves.easeOut.transform(((t - 0.4) / 0.6).clamp(0, 1));
    if (drawn == 0) return;
    final check = Path()
      ..moveTo(size.width * 0.29, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.72, size.height * 0.36);
    final line = check.computeMetrics().single;
    canvas.drawPath(
      line.extractPath(0, line.length * drawn),
      Paint()
        ..color = PosColors.teal
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.09
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t;
}

/// The label of a button, or a spinner while it works.
class BusyLabel extends StatelessWidget {
  const BusyLabel(this.text, {super.key, required this.busy});

  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) => busy
      ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            const SizedBox(width: 12),
            Flexible(child: Text(text)),
          ],
        )
      : Text(text);
}
