import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The full cart the opening animation ends on, standing still.
class CartMark extends StatelessWidget {
  const CartMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    // Drawn for a cart of 104.
    final unit = size / 104;
    Widget item(int index, double height, Color color) => Positioned(
      left: (52 + (index - 1) * 20 + 5 - 8.5) * unit,
      bottom: 62 * unit,
      child: Container(
        width: 17 * unit,
        height: height * unit,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4 * unit),
        ),
      ),
    );

    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            item(0, 30, const Color(0xFFFFD28A)),
            item(1, 38, PosColors.mist),
            item(2, 24, const Color(0xFFFF9E8A)),
            Icon(Icons.shopping_cart_outlined, size: size, color: Colors.white),
          ],
        ),
      ),
    );
  }
}
