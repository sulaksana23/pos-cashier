import 'package:material_ui/material_ui.dart';

import '../data/catalog.dart';
import '../logic/cart.dart';
import '../logic/money.dart';
import '../theme.dart';

/// Chooses a pack size or the options of a product. Closes with the line to add.
class ProductOptions extends StatefulWidget {
  const ProductOptions(this.product, {super.key});

  final Product product;

  @override
  State<ProductOptions> createState() => _ProductOptionsState();
}

class _ProductOptionsState extends State<ProductOptions> {
  ProductUnit? _unit;
  final Map<ModifierGroup, Set<ModifierOption>> _chosen = {};

  Product get _product => widget.product;

  /// A sealed pack has no options to choose.
  bool get _hasOptions => _unit == null;

  List<ModifierOption> get _options => _hasOptions
      ? [for (final options in _chosen.values) ...options]
      : const [];

  bool get _complete =>
      !_hasOptions ||
      _product.modifierGroups.every(
        (group) => !group.isRequired || (_chosen[group]?.isNotEmpty ?? false),
      );

  void _toggle(ModifierGroup group, ModifierOption option) => setState(() {
    final options = _chosen.putIfAbsent(group, () => {});
    if (options.remove(option)) return;
    if (!group.isMultiple) options.clear();
    options.add(option);
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price =
        (_unit?.price ?? _product.price) +
        _options.fold<int>(0, (sum, option) => sum + option.price);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Text(_product.name, style: theme.textTheme.titleLarge),
                if (_product.units.isNotEmpty) ...[
                  _heading('Satuan', null),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      ChoiceChip(
                        label: Text('Satuan, ${rupiah(_product.price)}'),
                        selected: _unit == null,
                        onSelected: (_) => setState(() => _unit = null),
                      ),
                      for (final unit in _product.units)
                        ChoiceChip(
                          label: Text(
                            '${unit.name} isi ${unit.qty}, ${rupiah(unit.price)}',
                          ),
                          selected: _unit == unit,
                          onSelected: (_) => setState(() => _unit = unit),
                        ),
                    ],
                  ),
                ],
                if (_hasOptions)
                  for (final group in _product.modifierGroups) ...[
                    _heading(
                      group.name,
                      group.isRequired
                          ? 'Wajib'
                          : group.isMultiple
                          ? 'Boleh lebih dari satu'
                          : null,
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final option in group.options)
                          FilterChip(
                            label: Text(
                              option.price == 0
                                  ? option.name
                                  : '${option.name} +${rupiah(option.price)}',
                            ),
                            selected: _chosen[group]?.contains(option) ?? false,
                            onSelected: (_) => _toggle(group, option),
                          ),
                      ],
                    ),
                  ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: FilledButton(
              onPressed: _complete
                  ? () => Navigator.pop(
                      context,
                      CartLine(
                        product: _product,
                        unit: _unit,
                        options: _options,
                      ),
                    )
                  : null,
              child: Row(
                children: [
                  const Expanded(child: Text('Tambah ke keranjang')),
                  Text(rupiah(price), style: type(15, 700)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heading(String text, String? hint) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Row(
      children: [
        Text(text, style: Theme.of(context).textTheme.titleSmall),
        if (hint != null) ...[
          const SizedBox(width: 8),
          Text(hint, style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}
