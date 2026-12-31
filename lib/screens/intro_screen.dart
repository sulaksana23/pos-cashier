import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/money.dart';
import '../theme.dart';

/// Walks a new cashier through a working day in four steps.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  static const _steps = [
    (
      'Buka shift',
      'Hitung uang di laci, lalu buka shift di tab Shift. Selesai berjualan, '
          'tutup shift di tempat yang sama.',
      _drawer,
    ),
    (
      'Ketuk produk',
      'Setiap ketukan menambah satu barang ke keranjang. Bisa juga cari nama '
          'atau pindai barcode.',
      _products,
    ),
    (
      'Terima pembayaran',
      'Pilih tunai, QRIS, transfer, atau kartu. Untuk tunai, kembaliannya '
          'langsung dihitung.',
      _payment,
    ),
    (
      'Tetap jualan saat offline',
      'Koneksi putus? Penjualan disimpan di HP dan terkirim sendiri saat '
          'server terhubung lagi.',
      _offline,
    ),
  ];

  final _pages = PageController();
  int _page = 0;

  bool get _last => _page == _steps.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int page) => unawaited(
    _pages.animateToPage(
      page,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    ),
  );

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: PosColors.deep,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Visibility.maintain(
                  visible: !_last,
                  child: TextButton(
                    onPressed: widget.onDone,
                    style: TextButton.styleFrom(
                      foregroundColor: PosColors.foam,
                    ),
                    child: const Text('Lewati'),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: _steps.length,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (_, index) => _step(index),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _steps.length; i++) _number(i),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _last
                            ? widget.onDone
                            : () => _goTo(_page + 1),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: PosColors.deep,
                        ),
                        child: Text(_last ? 'Mulai berjualan' : 'Lanjut'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _number(int index) {
    final current = index == _page;
    return Semantics(
      button: true,
      selected: current,
      label: 'Langkah ${index + 1} dari ${_steps.length}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _goTo(index),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: current ? 60 : 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: current ? Colors.white : PosColors.teal,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              '${index + 1}',
              textScaler: TextScaler.noScaling,
              style: type(
                15,
                700,
                color: current ? PosColors.deep : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(int index) {
    final (title, text, picture) = _steps[index];
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: SizedBox(
                    height: (box.maxHeight * 0.52).clamp(130, 300),
                    child: FittedBox(
                      child: SizedBox(
                        width: 300,
                        height: 280,
                        // Plays again each time the step comes into view.
                        child: MediaQuery.withNoTextScaling(
                          child: TweenAnimationBuilder(
                            key: ValueKey(index == _page),
                            tween: Tween<double>(begin: 0, end: 1),
                            duration: const Duration(milliseconds: 1100),
                            builder: (_, t, _) => picture(t),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: type(22, 700, height: 1.2, color: Colors.white),
                ),
                const SizedBox(height: 10),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: type(15, 400, height: 1.45, color: PosColors.foam),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

double _part(
  double t,
  double from,
  double to, [
  Curve curve = Curves.easeOut,
]) => curve.transform(((t - from) / (to - from)).clamp(0, 1));

Widget _card({
  required double width,
  required double height,
  required Widget child,
  Color color = Colors.white,
}) => Container(
  width: width,
  height: height,
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(16),
  ),
  child: child,
);

/// A till whose drawer slides open with the notes in it.
Widget _drawer(double t) {
  final open = _part(t, 0.15, 0.7, Curves.easeOutBack);
  return Stack(
    alignment: Alignment.topCenter,
    children: [
      Positioned(
        top: 118 + open * 62,
        child: Container(
          width: 216,
          height: 74,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 18),
          decoration: BoxDecoration(
            color: PosColors.ink,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              for (final color in const [
                Color(0xFFFF9E8A),
                Color(0xFF8CC8F0),
                Color(0xFFA9DDB0),
                Color(0xFFFFD28A),
              ])
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      Positioned(
        top: 24,
        child: _card(
          width: 250,
          height: 160,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Uang awal di laci',
                style: type(13, 500, color: PosColors.muted),
              ),
              Text(
                rupiah((_part(t, 0.3, 0.95) * 200).round() * 1000),
                style: type(24, 700, color: PosColors.ink),
              ),
              const Spacer(),
              Container(
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PosColors.teal,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Buka shift',
                  style: type(14, 600, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// Three products of which the middle one drops into the cart.
Widget _products(double t) {
  final fall = _part(t, 0.3, 0.75, Curves.easeInOutCubic);
  final landed = t > 0.72;
  Widget icon(IconData icon, Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(size / 4),
    ),
    child: Icon(icon, size: size * 0.55, color: PosColors.deep),
  );

  return Stack(
    children: [
      for (final (index, (picture, color, price)) in const [
        (Icons.local_drink_outlined, Color(0xFFCFE6FB), 5000),
        (Icons.coffee_outlined, Color(0xFFFDEFD3), 15000),
        (Icons.bakery_dining_outlined, Color(0xFFFFE0D6), 20000),
      ].indexed)
        Positioned(
          left: index * 102,
          top: 20,
          child: _card(
            width: 94,
            height: 128,
            child: Column(
              children: [
                icon(picture, color, 62),
                const Spacer(),
                FittedBox(
                  child: Text(
                    rupiah(price),
                    style: type(13, 700, color: PosColors.ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 24,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: PosColors.teal,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.shopping_cart_outlined, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                landed ? '1 barang' : 'Keranjang',
                style: type(15, 600, color: Colors.white),
              ),
              const Spacer(),
              Text(
                rupiah(landed ? 15000 : 0),
                style: type(16, 700, color: Colors.white),
              ),
            ],
          ),
        ),
      ),
      if (fall > 0 && !landed)
        Positioned(
          left: 119 - fall * 110,
          top: 34 + fall * 158,
          child: Transform.scale(
            scale: 1 - fall * 0.5,
            child: icon(Icons.coffee_outlined, const Color(0xFFFDEFD3), 62),
          ),
        ),
    ],
  );
}

/// The payment display counting the money and the change.
Widget _payment(double t) {
  Widget row(String label, int amount, Color color, double size) => Row(
    children: [
      Expanded(
        child: Text(label, style: type(14, 500, color: PosColors.muted)),
      ),
      Text(rupiah(amount), style: type(size, 700, color: color)),
    ],
  );

  const methods = [
    Icons.payments_outlined,
    Icons.qr_code_2,
    Icons.account_balance_outlined,
    Icons.credit_card,
  ];
  return Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final (index, method) in methods.indexed)
            Transform.scale(
              scale: _part(
                t,
                index * 0.08,
                0.3 + index * 0.08,
                Curves.easeOutBack,
              ),
              child: Container(
                width: 66,
                height: 58,
                decoration: BoxDecoration(
                  color: index == 0 ? PosColors.teal : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  method,
                  size: 28,
                  color: index == 0 ? Colors.white : PosColors.teal,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      _card(
        width: 300,
        height: 150,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            row('Total', 15000, PosColors.ink, 18),
            row(
              'Diterima',
              (_part(t, 0.35, 0.65) * 20).round() * 1000,
              PosColors.ink,
              18,
            ),
            const Divider(height: 1),
            row(
              'Kembalian',
              (_part(t, 0.65, 0.95) * 5).round() * 1000,
              PosColors.teal,
              26,
            ),
          ],
        ),
      ),
    ],
  );
}

/// Receipts that wait on the phone and then travel to the cloud.
Widget _offline(double t) {
  final sent = _part(t, 0.4, 0.9, Curves.easeInOutCubic);
  final done = t > 0.88;
  return Stack(
    alignment: Alignment.topCenter,
    children: [
      Positioned(
        top: 12,
        child: Icon(
          done
              ? Icons.cloud_done
              : t < 0.35
              ? Icons.cloud_off
              : Icons.cloud,
          size: 104,
          color: t < 0.35 ? const Color(0xFFFFD28A) : Colors.white,
        ),
      ),
      Positioned(
        bottom: 0,
        child: Container(
          width: 118,
          height: 130,
          decoration: const BoxDecoration(
            color: PosColors.ink,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: PosColors.mist,
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Center(
              child: Text(
                done ? 'Terkirim' : '3 menunggu',
                style: type(13, 700, color: PosColors.deep),
              ),
            ),
          ),
        ),
      ),
      if (!done)
        for (var i = 0; i < 3; i++)
          Positioned(
            top: 160 - _part(sent, i * 0.15, 0.7 + i * 0.15) * 108,
            left: 104 + i * 34,
            child: Container(
              width: 24,
              height: 32,
              padding: const EdgeInsets.fromLTRB(5, 7, 5, 0),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: PosColors.teal, width: 1.5),
              ),
              child: const Column(
                children: [
                  Divider(height: 5, thickness: 2, color: PosColors.teal),
                  Divider(height: 5, thickness: 2, color: PosColors.teal),
                ],
              ),
            ),
          ),
    ],
  );
}
