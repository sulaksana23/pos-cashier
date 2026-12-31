import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/cart.dart';
import '../logic/money.dart';
import '../theme.dart';
import 'common.dart';

Future<void> showOrderSheet(BuildContext context, AppState state) =>
    _sheet(context, _OrderSheet(state));

Future<void> showDiscountSheet(BuildContext context, AppState state) =>
    _sheet(context, _DiscountSheet(state));

Future<void> _sheet(BuildContext context, Widget child) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: child,
          ),
        ),
      ),
    );

/// How the order is served and who it is for.
class _OrderSheet extends StatefulWidget {
  const _OrderSheet(this.state);

  final AppState state;

  @override
  State<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends State<_OrderSheet> {
  late String _type = widget.state.order.type;
  late String? _table = widget.state.order.table;
  late final _customer = TextEditingController(
    text: widget.state.order.customerName,
  );

  @override
  void dispose() {
    _customer.dispose();
    super.dispose();
  }

  void _save() {
    widget.state.editOrder(
      (order) => order
        ..type = _type
        ..table = _type == 'dine_in' ? _table : null
        ..customerName = _customer.text.trim(),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = widget.state.catalog;
    if (catalog == null) return const SizedBox();
    final titles = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Rincian pesanan', style: titles.titleLarge),
        const SizedBox(height: 16),
        if (catalog.servesTables) ...[
          Wrap(
            spacing: 8,
            children: [
              for (final MapEntry(:key, :value) in orderTypes.entries)
                ChoiceChip(
                  label: Text(value),
                  selected: _type == key,
                  onSelected: (_) => setState(() => _type = key),
                ),
            ],
          ),
          if (_type == 'dine_in' && catalog.tables.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Meja', style: titles.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                for (final table in catalog.tables)
                  ChoiceChip(
                    label: Text(table),
                    selected: _table == table,
                    onSelected: (on) =>
                        setState(() => _table = on ? table : null),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
        ],
        TextField(
          controller: _customer,
          maxLength: 100,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => _save(),
          decoration: const InputDecoration(
            labelText: 'Nama pelanggan (opsional)',
            counterText: '',
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(onPressed: _save, child: const Text('Simpan pesanan')),
      ],
    );
  }
}

class _DiscountSheet extends StatefulWidget {
  const _DiscountSheet(this.state);

  final AppState state;

  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  late final _amount = TextEditingController(
    text: widget.state.order.discount == 0
        ? ''
        : ribuan(widget.state.order.discount),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Totals _totals(int discount) => Totals.of(
    widget.state.cart,
    widget.state.catalog!,
    cash: true,
    discount: discount,
  );

  @override
  Widget build(BuildContext context) {
    final catalog = widget.state.catalog;
    if (catalog == null) return const SizedBox();
    final discount = parseRupiah(_amount.text);
    final totals = _totals(discount);
    final overLimit = totals.overLimit(catalog.maxDiscount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Diskon', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        RupiahField(
          controller: _amount,
          label: 'Potongan harga',
          autofocus: true,
          errorText: overLimit
              ? 'Paling banyak ${catalog.maxDiscount}% dari subtotal. Minta admin untuk diskon lebih besar.'
              : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final percent in const [5, 10, 20])
              if (percent <= catalog.maxDiscount)
                ActionChip(
                  label: Text('$percent%'),
                  onPressed: () => setState(
                    () => _amount.text = ribuan(
                      _totals(0).subtotal * percent ~/ 100,
                    ),
                  ),
                ),
          ],
        ),
        const SizedBox(height: 16),
        AmountRow('Total setelah diskon', totals.total, strong: true),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: overLimit
              ? null
              : () {
                  widget.state.editOrder(
                    (order) => order.discount = totals.manualDiscount,
                  );
                  Navigator.pop(context);
                },
          child: Text(discount == 0 ? 'Tanpa diskon' : 'Pasang diskon'),
        ),
      ],
    );
  }
}

/// One line that shows a setting of the sale and opens the sheet to change it.
class OrderTile extends StatelessWidget {
  const OrderTile(this.icon, this.text, this.onTap, {super.key});

  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: PosColors.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: type(14, 500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.chevron_right, color: PosColors.muted),
        ],
      ),
    ),
  );
}
