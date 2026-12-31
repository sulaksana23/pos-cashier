import 'package:material_ui/material_ui.dart';

/// A strip of receipt paper, torn off at the bottom.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => PhysicalShape(
    clipper: const _TornEdge(),
    color: Colors.white,
    elevation: 2,
    shadowColor: const Color(0x55134E60),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: child,
    ),
  );
}

class _TornEdge extends CustomClipper<Path> {
  const _TornEdge();

  @override
  Path getClip(Size size) {
    const depth = 7.0;
    final teeth = (size.width / 14).round();
    final width = size.width / teeth;
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - depth);
    for (var tooth = teeth; tooth > 0; tooth--) {
      path
        ..lineTo((tooth - 0.5) * width, size.height)
        ..lineTo((tooth - 1) * width, size.height - depth);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => false;
}

/// The dashed rule printers put between the parts of a receipt.
class DashedRule extends StatelessWidget {
  const DashedRule({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _Dashes()),
    ),
  );
}

class _Dashes extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF9AA8B8);
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}
