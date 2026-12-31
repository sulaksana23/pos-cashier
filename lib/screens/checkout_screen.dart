import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/cart.dart';
import '../logic/money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/keypad.dart';
import '../widgets/motion.dart';
import 'receipt_screen.dart';

/// Takes the payment and goes on to the receipt.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(this.state, {super.key});

  final AppState state;

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  int _paid = 0;
  String _method = 'cash';
  bool _busy = false;

  /// What is being paid; the cart is already empty once the sale is stored.
  Totals? _paying;
  String? _error;

  static const _icons = {
    'cash': Icons.payments_outlined,
    'qris': Icons.qr_code_2,
    'transfer': Icons.account_balance_outlined,
    'card': Icons.credit_card,
  };

  Future<void> _submit(Totals totals) async {
    if (_busy) return;
    setState(() {
      _paying = totals;
      _busy = true;
      _error = null;
    });
    try {
      final sale = await widget.state.checkout(
        Checkout(method: _method, paid: _paid),
      );
      if (!mounted) return;
      unawaited(HapticFeedback.mediumImpact());
      await Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) =>
              ReceiptScreen(widget.state, sale.clientId, justSold: true),
        ),
        (route) => route.isFirst,
      );
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _error = reasonOf(error);
          _busy = false;
          _paying = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Leaving halfway would hide whether the sale was recorded.
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListenableBuilder(
              listenable: widget.state,
              builder: (context, _) => widget.state.catalog == null
                  ? const SizedBox()
                  : _form(context),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _form(BuildContext context) {
    final cash = _method == 'cash';
    final totals =
        _paying ??
        Totals.of(
          widget.state.cart,
          widget.state.catalog!,
          cash: cash,
          discount: widget.state.order.discount,
        );
    final enough = !cash || _paid >= totals.total;

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  // The keys sit low, within reach of the thumb.
                  mainAxisAlignment: cash
                      ? MainAxisAlignment.spaceBetween
                      : MainAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _display(totals.total, cash),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            children: [
                              for (final MapEntry(:key, :value)
                                  in paymentMethods.entries)
                                Expanded(child: _methodTile(key, value)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.topCenter,
                        children: [...previous, ?current],
                      ),
                      child: cash
                          ? Column(
                              key: const ValueKey(true),
                              children: [
                                SizedBox(
                                  height: 40,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    children: [
                                      for (final amount in quickAmounts(
                                        totals.total,
                                      ))
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          child: ActionChip(
                                            label: Text(
                                              amount == totals.total
                                                  ? 'Uang pas'
                                                  : ribuan(amount),
                                            ),
                                            onPressed: () =>
                                                setState(() => _paid = amount),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Padding(
                                  // With the keys' own margin this lines up at 20.
                                  padding: const EdgeInsets.fromLTRB(
                                    15,
                                    0,
                                    15,
                                    11,
                                  ),
                                  child: Keypad(
                                    value: _paid,
                                    // What the display, methods and quick amounts leave over.
                                    keyHeight: ((box.maxHeight - 282) / 4 - 10)
                                        .clamp(42, 48),
                                    onChanged: (paid) =>
                                        setState(() => _paid = paid),
                                  ),
                                ),
                              ],
                            )
                          : Padding(
                              key: ValueKey(_method),
                              padding: const EdgeInsets.fromLTRB(
                                32,
                                24,
                                32,
                                16,
                              ),
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: PosColors.mist,
                                    child: Icon(
                                      _icons[_method],
                                      size: 26,
                                      color: PosColors.deep,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Pastikan ${rupiah(totals.total)} lewat ${paymentMethods[_method]} '
                                    'sudah masuk, baru selesaikan penjualan.',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: PosColors.line)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _error!,
                    style: type(14, 500, color: PosColors.rose),
                  ),
                ),
              FilledButton(
                onPressed: _busy || !enough || widget.state.cart.isEmpty
                    ? null
                    : () => unawaited(_submit(totals)),
                child: BusyLabel(
                  _busy ? 'Menyimpan…' : 'Selesaikan penjualan',
                  busy: _busy,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Reads like the display on a till: what is due, what came in, what goes back.
  Widget _display(int total, bool cash) {
    const soft = PosColors.foam;
    final left = _paid - total;

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: PosColors.deep,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Total bayar', style: type(12, 500, color: soft)),
            const SizedBox(height: 2),
            FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: Text(
                rupiah(total),
                style: type(24, 700, height: 1.2, color: Colors.white),
              ),
            ),
            if (cash) ...[
              const SizedBox(height: 14),
              _displayRow('Diterima', rupiah(_paid), soft),
              const SizedBox(height: 6),
              _displayRow(
                left >= 0 || _paid == 0 ? 'Kembalian' : 'Masih kurang',
                rupiah(_paid == 0 ? 0 : left.abs()),
                left < 0 && _paid > 0 ? const Color(0xFFFFD28A) : Colors.white,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _displayRow(String label, String amount, Color color) => Row(
    children: [
      Expanded(
        child: Text(label, style: type(13, 500, color: color)),
      ),
      Text(amount, style: type(14, 700, color: color)),
    ],
  );

  Widget _methodTile(String method, String label) {
    final selected = _method == method;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: selected ? PosColors.teal : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? PosColors.teal : PosColors.line,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: _busy ? null : () => setState(() => _method = method),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 11,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    children: [
                      Icon(
                        _icons[method],
                        size: 18,
                        color: selected ? Colors.white : PosColors.teal,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        label,
                        style: type(
                          12,
                          600,
                          color: selected ? Colors.white : PosColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The exact total and the notes a customer is likely to hand over.
List<int> quickAmounts(int total) => {
  total,
  for (final note in const [5000, 10000, 20000, 50000, 100000])
    (total / note).ceil() * note,
}.where((amount) => amount > 0).toList()..sort();
