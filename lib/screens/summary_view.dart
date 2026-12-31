import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/money.dart';
import '../logic/summary.dart';
import '../theme.dart';
import '../widgets/bar_chart.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// How selling is going, from the sales on this phone; works offline.
class SummaryView extends StatefulWidget {
  const SummaryView(this.state, {super.key});

  final AppState state;

  @override
  State<SummaryView> createState() => _SummaryViewState();
}

class _SummaryViewState extends State<SummaryView> {
  Period _period = Period.today;

  @override
  Widget build(BuildContext context) {
    final summary = SalesSummary.of(
      widget.state.sales,
      _period,
      DateTime.now(),
    );
    final waiting = widget.state.waiting.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final period in Period.values)
              ChoiceChip(
                label: Text(period.label),
                selected: _period == period,
                onSelected: (_) => setState(() => _period = period),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: RollingAmount(
            summary.total,
            from: 0,
            style: type(28, 700, height: 1.2),
          ),
        ),
        if (summary.change case final change?) _change(change),
        Text(
          waiting == 0
              ? 'Penjualan di HP ini'
              : 'Penjualan di HP ini, $waiting belum terkirim',
          style: type(13, 400, color: PosColors.muted),
        ),
        const SizedBox(height: 16),
        if (summary.count == 0)
          const Panel(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Column(
                children: [
                  Icon(Icons.bar_chart, size: 44, color: PosColors.teal),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada penjualan di periode ini.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else ...[
          Panel(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: SalesChart(summary, key: ValueKey(_period)),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fact('Transaksi', ribuan(summary.count)),
                  _fact('Barang', ribuan(summary.items)),
                  _fact('Rata-rata', rupiah(summary.average), flex: 2),
                ],
              ),
            ),
          ),
          if (summary.products.isNotEmpty)
            _ranking(
              'Produk terlaris',
              summary.products.take(5).toList(),
              (share) => share.count,
              (share) => '${ribuan(share.count)} terjual',
            ),
          _ranking(
            'Cara bayar',
            summary.methods,
            (share) => share.amount,
            (share) => '${ribuan(share.count)} transaksi',
          ),
        ],
      ],
    );
  }

  Widget _change(int change) {
    final than = _period == Period.today
        ? 'kemarin di jam yang sama'
        : '7 hari sebelumnya';
    final (icon, color, text) = switch (change) {
      > 0 => (Icons.trending_up, PosColors.teal, 'Naik $change% dari $than'),
      < 0 => (
        Icons.trending_down,
        PosColors.amber,
        'Turun ${-change}% dari $than',
      ),
      _ => (Icons.trending_flat, PosColors.muted, 'Sama dengan $than'),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: type(13, 600, color: color)),
          ),
        ],
      ),
    );
  }

  Widget _fact(String label, String value, {int flex = 1}) => Expanded(
    flex: flex,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(value, style: type(16, 700)),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type(12, 400, color: PosColors.muted),
        ),
      ],
    ),
  );

  Widget _ranking(
    String title,
    List<Share> shares,
    int Function(Share) measure,
    String Function(Share) note,
  ) {
    final most = shares.map(measure).reduce((a, b) => a > b ? a : b);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: type(15, 600)),
          const SizedBox(height: 8),
          Panel(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                children: [
                  for (final share in shares)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(share.name, style: type(14, 500)),
                              ),
                              const SizedBox(width: 12),
                              Text(rupiah(share.amount), style: type(14, 700)),
                            ],
                          ),
                          Text(
                            note(share),
                            style: type(12, 400, color: PosColors.muted),
                          ),
                          const SizedBox(height: 6),
                          TweenAnimationBuilder(
                            tween: Tween<double>(
                              begin: 0,
                              end: most == 0 ? 0 : measure(share) / most,
                            ),
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeOutCubic,
                            builder: (_, value, _) => ExcludeSemantics(
                              child: LinearProgressIndicator(
                                value: value,
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(3),
                                backgroundColor: PosColors.paper,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
