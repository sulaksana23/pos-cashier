import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/cart.dart';
import '../logic/money.dart';
import '../screens/checkout_screen.dart';
import '../theme.dart';
import 'common.dart';
import 'motion.dart';
import 'order_sheets.dart';
import 'product_image.dart';

/// The basket with its totals: a page of its own on phones, a side panel on tablets.
class CartPanel extends StatelessWidget {
  const CartPanel(this.state, {super.key});

  final AppState state;

  void _pay(BuildContext context) => unawaited(
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => CheckoutScreen(state))),
  );

  Future<void> _editNote(BuildContext context, CartLine line) async {
    final controller = TextEditingController(text: line.note);
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Catatan ${line.name}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 255,
          decoration: const InputDecoration(hintText: 'Misalnya: tanpa gula'),
          onSubmitted: (text) => Navigator.pop(context, text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (note != null) state.setNote(line, note);
  }

  String get _orderText {
    final order = state.order;
    final serves = state.catalog!.servesTables;
    final parts = [
      if (serves) orderTypes[order.type]!,
      if (serves && order.type == 'dine_in' && order.table != null)
        'Meja ${order.table}',
      if (order.customerName.isNotEmpty) order.customerName,
    ];
    return parts.isEmpty ? 'Tambah nama pelanggan' : parts.join(', ');
  }

  // A scaffold of its own, so messages never cover the pay button.
  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      body: Builder(builder: _items),
      bottomNavigationBar: state.cart.isEmpty ? null : _totals(context),
    ),
  );

  Totals get _priced => Totals.of(
    state.cart,
    state.catalog!,
    cash: true,
    discount: state.order.discount,
  );

  Widget _items(BuildContext context) {
    if (state.cart.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.shopping_cart_outlined,
                size: 44,
                color: PosColors.teal,
              ),
              const SizedBox(height: 12),
              Text(
                'Keranjang masih kosong',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              const Text(
                'Ketuk produk untuk menambahkannya.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final totals = _priced;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        OrderTile(
          state.catalog!.servesTables
              ? Icons.room_service_outlined
              : Icons.person_outline,
          _orderText,
          () => unawaited(showOrderSheet(context, state)),
        ),
        const Divider(height: 1),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              for (final line in totals.lines) ...[
                _swipeable(context, line),
                const Divider(height: 1),
              ],
            ],
          ),
        ),
        OrderTile(
          Icons.sell_outlined,
          totals.manualDiscount == 0
              ? 'Tambah diskon'
              : 'Diskon ${rupiah(totals.manualDiscount)}',
          () => unawaited(showDiscountSheet(context, state)),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: state.clearCart,
            style: TextButton.styleFrom(
              foregroundColor: PosColors.rose,
              padding: const EdgeInsets.only(right: 12),
            ),
            icon: const Icon(Icons.delete_outline, size: 20),
            label: const Text('Kosongkan keranjang'),
          ),
        ),
      ],
    );
  }

  Widget _totals(BuildContext context) {
    final totals = _priced;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: PosColors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (totals.subtotal != totals.total)
            AmountRow('Subtotal', totals.subtotal),
          if (totals.promotionDiscount > 0)
            AmountRow('Promo', -totals.promotionDiscount),
          if (totals.manualDiscount > 0)
            AmountRow('Diskon', -totals.manualDiscount),
          if (totals.tax > 0) AmountRow('Pajak', totals.tax),
          if (totals.rounding > 0)
            AmountRow('Pembulatan tunai', -totals.rounding),
          AmountRow('Total', totals.total, strong: true, rolls: true),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => _pay(context),
            child: const Text('Bayar'),
          ),
        ],
      ),
    );
  }

  void _remove(BuildContext context, CartLine line) {
    state.setQty(line, 0);
    if (state.cart.contains(line)) return;
    say(context, '${line.name} dihapus.', undo: () => state.add(line));
  }

  Widget _swipeable(BuildContext context, PricedLine priced) => Dismissible(
    key: ObjectKey(priced.line),
    direction: DismissDirection.endToStart,
    onDismissed: (_) => _remove(context, priced.line),
    background: Container(
      color: const Color(0xFFFFE4E8),
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 20),
      child: const Icon(Icons.delete_outline, color: PosColors.rose),
    ),
    child: _line(context, priced),
  );

  Widget _line(BuildContext context, PricedLine priced) {
    final line = priced.line;
    final small = Theme.of(context).textTheme.bodySmall;
    void change(int by) {
      if (line.qty + by == 0) return _remove(context, line);
      if (!state.setQty(line, line.qty + by)) {
        say(context, 'Stok ${line.product.name} tidak cukup.');
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox.square(
              dimension: 52,
              child: ProductImage(state, line.product, letter: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.name, style: type(14, 600, height: 1.25)),
                if (line.optionLabel.isNotEmpty)
                  Text(line.optionLabel, style: small),
                if (priced.promotion != null)
                  Text(
                    '${priced.promotion}, hemat ${rupiah(priced.discount)}',
                    style: small?.copyWith(color: PosColors.teal),
                  ),
                InkWell(
                  onTap: () => unawaited(_editNote(context, line)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      line.note.isEmpty ? 'Tambah catatan' : line.note,
                      style: type(12, 500, color: PosColors.teal),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              RollingAmount(priced.net, style: type(14, 700)),
              const SizedBox(height: 6),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: Colors.white,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _step(
                      line.qty == 1 ? Icons.delete_outline : Icons.remove,
                      line.qty == 1 ? 'Hapus' : 'Kurangi',
                      () => change(-1),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 24),
                      child: Bump(
                        value: line.qty,
                        child: Text(
                          '${line.qty}',
                          textAlign: TextAlign.center,
                          style: type(15, 700),
                        ),
                      ),
                    ),
                    _step(Icons.add, 'Tambah', () => change(1)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _step(IconData icon, String label, VoidCallback onPressed) =>
      IconButton(
        tooltip: label,
        onPressed: onPressed,
        iconSize: 20,
        color: PosColors.teal,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        icon: Icon(icon),
      );
}
