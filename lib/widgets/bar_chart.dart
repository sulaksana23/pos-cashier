import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/money.dart';
import '../logic/summary.dart';
import '../theme.dart';

/// Sales per hour or day. Opens on the busiest bar; tap or drag to read another.
class SalesChart extends StatefulWidget {
  const SalesChart(this.summary, {super.key});

  final SalesSummary summary;

  @override
  State<SalesChart> createState() => _SalesChartState();
}

class _SalesChartState extends State<SalesChart> {
  int? _picked;

  void _pick(double x, double width) {
    final slots = widget.summary.slots.length;
    final index = (x / width * slots).floor().clamp(0, slots - 1);
    if (index == _picked) return;
    HapticFeedback.selectionClick();
    setState(() => _picked = index);
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    final selected = min(_picked ?? summary.peak, summary.slots.length - 1);
    final slot = summary.slots[selected];
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              _picked == null
                  ? 'Paling ramai: ${slot.when.replaceFirst('Pukul', 'pukul')}'
                  : slot.when,
              style: type(13, 500, color: PosColors.muted),
            ),
            Text(rupiah(slot.amount), style: type(13, 700)),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (_, box) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (at) => _pick(at.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (at) =>
                _pick(at.localPosition.dx, box.maxWidth),
            child: Semantics(
              label: [
                for (final slot in summary.slots)
                  if (slot.amount > 0) '${slot.when} ${rupiah(slot.amount)}',
              ].join(', '),
              child: TweenAnimationBuilder(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (_, grown, _) => CustomPaint(
                  size: Size(box.maxWidth, 150),
                  painter: _Bars(summary.slots, selected, grown, scaler),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Bars extends CustomPainter {
  _Bars(this.slots, this.selected, this.grown, this.scaler);

  final List<Slot> slots;
  final int selected;
  final double grown;
  final TextScaler scaler;

  TextPainter _text(String text, {bool strong = false}) => TextPainter(
    text: TextSpan(
      text: text,
      style: type(
        12,
        strong ? 700 : 400,
        color: strong ? PosColors.ink : PosColors.muted,
      ),
    ),
    textScaler: scaler,
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    final top = slots.fold(0, (most, slot) => max(most, slot.amount));
    final scale = _text(ringkas(top));
    final names = [for (final slot in slots) _text(slot.label)];
    final base = size.height - names.first.height - 6;
    final roof = scale.height + 4;
    final step = size.width / slots.length;
    final width = min(24.0, max(step - 2, 2.0));
    final rule = Paint()..color = PosColors.line;

    canvas
      ..drawRect(Rect.fromLTWH(0, roof, size.width, 1), rule)
      ..drawRect(Rect.fromLTWH(0, base, size.width, 1), rule);
    scale.paint(canvas, Offset.zero);

    for (var i = 0; i < slots.length; i++) {
      if (slots[i].amount == 0) continue;
      final height = max((base - roof) * slots[i].amount / top * grown, 2.0);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(
            step * (i + 0.5) - width / 2,
            base - height,
            width,
            height,
          ),
          topLeft: Radius.circular(min(4, width / 2)),
          topRight: Radius.circular(min(4, width / 2)),
        ),
        Paint()
          ..color = i == selected ? PosColors.teal : const Color(0xFF8CC3D2),
      );
    }

    // As many names as fit; the picked bar always has one.
    final widest = names.map((name) => name.width).reduce(max) + 8;
    final every = max(1, (widest / step).ceil());
    void name(int i, TextPainter text) => text.paint(
      canvas,
      Offset(
        (step * (i + 0.5) - text.width / 2).clamp(0, size.width - text.width),
        base + 6,
      ),
    );
    for (var i = 0; i < slots.length; i += every) {
      if ((i - selected).abs() >= every) name(i, names[i]);
    }
    name(selected, _text(slots[selected].label, strong: true));
  }

  @override
  bool shouldRepaint(_Bars old) =>
      old.slots != slots ||
      old.selected != selected ||
      old.grown != grown ||
      old.scaler != scaler;
}
