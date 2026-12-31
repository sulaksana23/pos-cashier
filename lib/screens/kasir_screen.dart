import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/catalog.dart';
import '../logic/cart.dart';
import '../logic/money.dart';
import '../theme.dart';
import '../widgets/cart_panel.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/product_image.dart';
import '../widgets/product_options.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class KasirScreen extends StatefulWidget {
  const KasirScreen(this.state, {super.key, required this.onOpen});

  final AppState state;
  final ValueChanged<HomeTab> onOpen;

  @override
  State<KasirScreen> createState() => _KasirScreenState();
}

class _KasirScreenState extends State<KasirScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _cartKey = GlobalKey();
  String? _category;
  bool _popular = false;

  AppState get _state => widget.state;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  List<Product> get _shown {
    final term = _search.text.trim().toLowerCase();
    return [
      for (final product
          in _popular ? _state.bestSellers() : _state.catalog!.products)
        if ((_category == null || product.category == _category) &&
            (term.isEmpty ||
                product.name.toLowerCase().contains(term) ||
                product.sku.toLowerCase().contains(term) ||
                (product.barcode?.toLowerCase().contains(term) ?? false)))
          product,
    ];
  }

  Future<void> _pick(Product product, [Rect? from]) async {
    var line = CartLine(product: product);
    if (product.modifierGroups.isNotEmpty || product.units.isNotEmpty) {
      final chosen = await showModalBottomSheet<CartLine>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => ProductOptions(product),
      );
      if (chosen == null) return;
      line = chosen;
    }
    _add(line, from);
  }

  void _add(CartLine line, [Rect? from]) {
    final added = _state.add(line);
    if (!mounted) return;
    if (!added) {
      say(context, 'Stok ${line.product.name} tidak cukup.');
    } else if (from != null) {
      flyToCart(
        context,
        from: from,
        cart: _cartKey,
        child: ProductImage(_state, line.product, letter: 24),
      );
    }
  }

  /// A barcode scanner types the code and presses Enter.
  void _submitSearch(String text) {
    final code = text.trim().toLowerCase();
    if (code.isEmpty) return;
    final products = _state.catalog!.products;

    for (final product in products) {
      for (final unit in product.units) {
        if (unit.barcode?.toLowerCase() == code) {
          _add(CartLine(product: product, unit: unit));
          return _clearSearch();
        }
      }
    }

    final exact =
        products.where((p) => p.barcode?.toLowerCase() == code).firstOrNull ??
        products.where((p) => p.sku.toLowerCase() == code).firstOrNull;
    final shown = _shown;
    final found = exact ?? (shown.length == 1 ? shown.first : null);
    if (found == null) {
      if (shown.isEmpty) say(context, 'Produk "$text" tidak ditemukan.');
      return;
    }
    _clearSearch();
    unawaited(_pick(found));
  }

  void _clearSearch() {
    setState(_search.clear);
    _searchFocus.requestFocus();
  }

  void _open(Widget screen) => unawaited(
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen)),
  );

  void _showCart() => _open(
    ListenableBuilder(
      listenable: _state,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Keranjang')),
        body: SafeArea(
          child: _state.catalog == null ? const SizedBox() : CartPanel(_state),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final catalog = _state.catalog!;
    final wide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(catalog.storeName, overflow: TextOverflow.ellipsis),
            Text(
              '${catalog.branch}, ${catalog.userName}',
              overflow: TextOverflow.ellipsis,
              style: type(12, 400, color: PosColors.foam),
            ),
          ],
        ),
        actions: [
          _SyncButton(_state, () => widget.onOpen(HomeTab.history)),
          IconButton(
            tooltip: _state.listLayout
                ? 'Tampilkan sebagai kotak'
                : 'Tampilkan sebagai daftar',
            onPressed: _state.toggleLayout,
            icon: Bump(
              value: _state.listLayout,
              child: Icon(
                _state.listLayout
                    ? Icons.grid_view_outlined
                    : Icons.view_list_outlined,
              ),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  if (_state.signedOut)
                    _Notice(
                      'Sesi berakhir. Penjualan disimpan di HP sampai Anda masuk lagi.',
                      'Masuk',
                      () => _open(LoginScreen(_state)),
                    )
                  else if (catalog.needsShift)
                    _Notice(
                      'Buka shift dulu supaya penjualan bisa dicatat server.',
                      'Buka shift',
                      () => widget.onOpen(HomeTab.shift),
                    ),
                  Container(
                    decoration: const BoxDecoration(
                      color: PosColors.deep,
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(20),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                    child: TextField(
                      controller: _search,
                      focusNode: _searchFocus,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: _submitSearch,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cari produk atau pindai barcode',
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Hapus pencarian',
                                icon: const Icon(Icons.close),
                                onPressed: _clearSearch,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (catalog.categories.isNotEmpty) _categories(catalog),
                  Expanded(child: _grid()),
                ],
              ),
            ),
            if (wide) ...[
              const VerticalDivider(width: 1),
              SizedBox(
                width: 390,
                child: ColoredBox(
                  key: _cartKey,
                  color: Colors.white,
                  child: CartPanel(_state),
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : AnimatedSwitcher(
              key: _cartKey,
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => SizeTransition(
                sizeFactor: animation,
                alignment: Alignment.topCenter,
                child: child,
              ),
              child: _state.cart.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : _cartBar(catalog),
            ),
    );
  }

  Widget _categories(Catalog catalog) => SizedBox(
    height: MediaQuery.textScalerOf(context).scale(20) + 26,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        if (_popular || _state.sales.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: const Text('Terlaris'),
              selected: _popular,
              onSelected: (_) => setState(() {
                _popular = true;
                _category = null;
              }),
            ),
          ),
        for (final category in [null, ...catalog.categories])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(category ?? 'Semua'),
              selected: !_popular && _category == category,
              onSelected: (_) => setState(() {
                _popular = false;
                _category = category;
              }),
            ),
          ),
      ],
    ),
  );

  Widget _grid() {
    final shown = _shown;
    return RefreshIndicator(
      onRefresh: () async {
        await _state.sync();
        if (mounted && !_state.online) {
          say(
            context,
            'Server tidak bisa dihubungi. Data terakhir tetap dipakai.',
          );
        }
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: KeyedSubtree(
          key: ValueKey((_category, _popular, _state.listLayout)),
          child: _products(shown),
        ),
      ),
    );
  }

  Widget _products(List<Product> shown) {
    Widget card(Product product, {required bool row}) => _ProductCard(
      product: product,
      state: _state,
      left: _state.leftFor(product),
      row: row,
      onTap: (from) => unawaited(_pick(product, from)),
    );

    return shown.isEmpty
        ? ListView(
            padding: const EdgeInsets.all(48),
            children: const [
              Text('Tidak ada produk yang cocok.', textAlign: TextAlign.center),
            ],
          )
        : _state.listLayout
        ? ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: shown.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, index) => card(shown[index], row: true),
          )
        : LayoutBuilder(
            builder: (context, box) {
              const gap = 10.0;
              final scaler = MediaQuery.textScalerOf(context);
              final room = box.maxWidth - 32 + gap;
              // Three across on a phone, more on a wider screen, fewer with large text.
              final columns = max(2, (room / (scaler.scale(144) + gap)).ceil());
              final width = room / columns - gap;
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                physics: const AlwaysScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  // A square picture, so it is whole at every width.
                  mainAxisExtent: width + 18 + scaler.scale(54),
                  mainAxisSpacing: gap,
                  crossAxisSpacing: gap,
                ),
                itemCount: shown.length,
                itemBuilder: (_, index) => card(shown[index], row: false),
              );
            },
          );
  }

  Widget _cartBar(Catalog catalog) {
    final totals = Totals.of(
      _state.cart,
      catalog,
      cash: true,
      discount: _state.order.discount,
    );
    final count = _state.cart.fold(0, (sum, line) => sum + line.qty);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: FilledButton(
          onPressed: _showCart,
          style: FilledButton.styleFrom(minimumSize: const Size(64, 52)),
          child: Row(
            children: [
              Bump(
                value: count,
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text('$count barang')),
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerRight,
                  fit: BoxFit.scaleDown,
                  child: RollingAmount(totals.total, style: type(16, 700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncButton extends StatelessWidget {
  const _SyncButton(this.state, this.onPressed);

  final AppState state;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final waiting = state.waiting.length;
    final connected = state.online && !state.signedOut;
    if (connected && waiting == 0) return const SizedBox();

    return Tooltip(
      message: waiting == 0
          ? 'Server tidak terhubung'
          : '$waiting penjualan belum terkirim',
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: PosColors.amber,
          backgroundColor: PosColors.amberMist,
        ),
        icon: Icon(connected ? Icons.cloud_upload_outlined : Icons.cloud_off),
        label: Text(waiting == 0 ? 'Offline' : '$waiting'),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, this.action, this.onPressed);

  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
    decoration: BoxDecoration(
      color: PosColors.amberMist,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Expanded(child: Text(text, style: type(13, 500, height: 1.3))),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(foregroundColor: PosColors.amber),
          child: Text(action),
        ),
      ],
    ),
  );
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.state,
    required this.left,
    required this.row,
    required this.onTap,
  });

  final Product product;
  final AppState state;
  final int left;

  /// One line of a list instead of a card in the grid.
  final bool row;

  /// Told where on the screen the card is.
  final ValueChanged<Rect> onTap;

  @override
  Widget build(BuildContext context) {
    final available = left > 0;
    final chosen = state.inCart(product);
    final (note, color) = switch (left) {
      <= 0 when chosen > 0 => ('Semua stok di keranjang', PosColors.amber),
      <= 0 => ('Habis', PosColors.rose),
      _ when product.hasExpired => ('Cek kedaluwarsa', PosColors.rose),
      <= 5 => ('Sisa ${ribuan(left)}', PosColors.amber),
      _ => ('Stok ${ribuan(left)}', PosColors.muted),
    };

    final image = Opacity(
      opacity: available || chosen > 0 ? 1 : 0.35,
      child: ProductImage(state, product, letter: row ? 22 : 32),
    );
    final badge = Bump(
      value: chosen,
      child: chosen == 0 ? const SizedBox() : _count(chosen),
    );
    final name = Text(
      product.name,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: type(14, 500, height: 1.2),
    );
    final price = Text(
      rupiah(product.price),
      style: type(15, 700),
      maxLines: 1,
    );
    final stock = Text(
      note,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: type(12, 400, height: 1.35, color: color),
    );

    // On the picture, so two whole rows of cards fit on a small phone.
    final pill = Align(
      alignment: Alignment.bottomLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: const ShapeDecoration(
          color: Colors.white,
          shape: StadiumBorder(),
        ),
        child: stock,
      ),
    );

    return Pressable(
      enabled: available,
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: chosen > 0
              ? const BorderSide(color: PosColors.teal, width: 2)
              : const BorderSide(color: PosColors.line),
        ),
        child: InkWell(
          onTap: available
              ? () {
                  final box = context.findRenderObject()! as RenderBox;
                  final size = row
                      ? Size.square(box.size.height)
                      : Size.square(box.size.width);
                  onTap(box.localToGlobal(Offset.zero) & size);
                }
              : null,
          child: row
              ? Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox.square(dimension: 56, child: image),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [name, const SizedBox(height: 2), stock],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [price, badge],
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          image,
                          Positioned(top: 6, right: 6, child: badge),
                          Positioned(left: 6, right: 6, bottom: 6, child: pill),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: name),
                            FittedBox(fit: BoxFit.scaleDown, child: price),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _count(int chosen) => Container(
    constraints: const BoxConstraints(minWidth: 30),
    height: 30,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: const ShapeDecoration(
      color: PosColors.teal,
      shape: StadiumBorder(),
    ),
    child: Center(
      widthFactor: 1,
      child: Text(
        '$chosen',
        textScaler: TextScaler.noScaling,
        style: type(14, 700, color: Colors.white),
      ),
    ),
  );
}
