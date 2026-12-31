import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app_state.dart';
import '../data/sale.dart';
import '../logic/money.dart';
import '../logic/receipt_text.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import '../widgets/paper.dart';

class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen(
    this.state,
    this.clientId, {
    super.key,
    this.justSold = false,
  });

  final AppState state;
  final String clientId;

  /// Straight from the checkout: celebrates and prints.
  final bool justSold;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final sale = state.sales.where((s) => s.clientId == clientId).firstOrNull;
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !justSold,
          title: Text(justSold ? 'Penjualan selesai' : 'Struk'),
        ),
        body: SafeArea(
          child: sale == null
              ? const Center(child: Text('Penjualan ini sudah dihapus.'))
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      children: [
                        if (justSold) _done(sale.receipt),
                        Expanded(child: _body(context, sale)),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _share(sale),
                                  child: const Text('Bagikan'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('Selesai'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      );
    },
  );

  void _share(StoredSale sale) => unawaited(
    SharePlus.instance.share(
      ShareParams(text: receiptText(sale.receipt, sale.soldAt)),
    ),
  );

  Widget _body(BuildContext context, StoredSale sale) {
    final small = Theme.of(context).textTheme.bodySmall;
    final receipt = sale.receipt;
    final refused = sale.status == SaleStatus.refused;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (sale.status != SaleStatus.synced)
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: refused ? const Color(0xFFFFE4E8) : PosColors.amberMist,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              refused
                  ? 'Ditolak server: ${sale.error}'
                  : 'Tersimpan di HP dan dikirim otomatis saat server terhubung.'
                        '${sale.error == null ? '' : '\n${sale.error}'}',
              style: type(
                13,
                500,
                height: 1.4,
                color: refused ? PosColors.rose : PosColors.amber,
              ),
            ),
          ),
        _printed(
          ReceiptPaper(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, line) in receipt.store.indexed)
                  Text(
                    line,
                    textAlign: TextAlign.center,
                    style: index == 0 ? type(16, 700) : small,
                  ),
                const DashedRule(),
                Text(receipt.number, style: type(14, 600)),
                Text(
                  '${tanggalJam(sale.soldAt)}, ${receipt.cashier}'
                  '${receipt.order.isEmpty ? '' : '\n${receipt.order}'}',
                  style: small,
                ),
                const DashedRule(),
                for (final (index, line) in receipt.lines.indexed)
                  Padding(
                    padding: EdgeInsets.only(top: index == 0 ? 0 : 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(line.name, style: type(14, 500)),
                              Text(
                                [
                                  '${line.qty} x ${rupiah(line.price)}',
                                  if (line.discount > 0)
                                    'diskon ${rupiah(line.discount)}',
                                ].join(', '),
                                style: small,
                              ),
                              if (line.detail.isNotEmpty)
                                Text(line.detail, style: small),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          rupiah(line.qty * line.price - line.discount),
                          style: type(14, 600),
                        ),
                      ],
                    ),
                  ),
                const DashedRule(),
                if (receipt.subtotal != receipt.total)
                  AmountRow('Subtotal', receipt.subtotal),
                if (receipt.discount > 0)
                  AmountRow('Diskon', -receipt.discount),
                if (receipt.tax > 0) AmountRow('Pajak', receipt.tax),
                AmountRow('Total', receipt.total, strong: true),
                AmountRow(receipt.method, receipt.paid),
                if (receipt.change > 0) AmountRow('Kembalian', receipt.change),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _done(Receipt receipt) => Container(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
    decoration: const BoxDecoration(
      color: PosColors.deep,
      borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
    ),
    child: Row(
      children: [
        const DrawnCheck(),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                receipt.change > 0 ? 'Kembalian' : 'Dibayar ${receipt.method}',
                style: type(14, 500, color: PosColors.foam),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: RollingAmount(
                  receipt.change > 0 ? receipt.change : receipt.total,
                  from: 0,
                  style: type(28, 700, height: 1.2, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  /// Feeds the receipt out of a slot, the way the till's printer does.
  Widget _printed(Widget paper) {
    if (!justSold) return paper;
    return Column(
      children: [
        Container(
          height: 10,
          decoration: BoxDecoration(
            color: PosColors.ink,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: TweenAnimationBuilder(
            tween: Tween<double>(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1100),
            curve: const Interval(0.25, 1, curve: Curves.easeInOut),
            builder: (_, fed, child) => ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: fed,
                child: child,
              ),
            ),
            child: paper,
          ),
        ),
      ],
    );
  }
}
