import 'dart:typed_data';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/catalog.dart';
import '../data/image_store.dart';
import '../theme.dart';

/// The product's picture, or its first letter until there is one.
class ProductImage extends StatefulWidget {
  const ProductImage(this.state, this.product, {super.key, this.letter = 32});

  final AppState state;
  final Product product;
  final double letter;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  Future<Uint8List?>? _picture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProductImage old) {
    super.didUpdateWidget(old);
    if (old.product.image != widget.product.image) _load();
  }

  void _load() {
    final image = widget.product.image;
    _picture = image == null
        ? null
        : widget.state.images?.load(
            Uri.parse(widget.state.server).resolve(image).toString(),
          );
  }

  /// A third wider than the box, so a 4:3 photo also fills its height sharply. In steps,
  /// so nearly equal boxes share one decoded picture.
  static int _decodeWidth(double pixels) =>
      ((pixels * 4 / 3 / 80).ceil() * 80).clamp(80, 480);

  @override
  Widget build(BuildContext context) {
    final name = widget.product.name;
    final letter = ColoredBox(
      color: PosColors.mist,
      child: Center(
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: type(widget.letter, 600, color: PosColors.teal),
        ),
      ),
    );

    // The name is always written next to it.
    return ExcludeSemantics(
      child: FutureBuilder(
        future: _picture,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null) return letter;
          return isSvg(bytes)
              ? SvgPicture.memory(
                  bytes,
                  fit: BoxFit.cover,
                  placeholderBuilder: (_) => letter,
                  errorBuilder: (_, _, _) => letter,
                )
              : LayoutBuilder(
                  builder: (context, box) => Image.memory(
                    bytes,
                    fit: BoxFit.cover,
                    cacheWidth: _decodeWidth(
                      box.maxWidth * MediaQuery.devicePixelRatioOf(context),
                    ),
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => letter,
                  ),
                );
        },
      ),
    );
  }
}
