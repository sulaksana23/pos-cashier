import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/sale.dart';
import '../logic/money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'receipt_screen.dart';
import 'summary_view.dart';

/// Sales made on this phone in the last 30 days, or only those the server doesn't have yet.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen(this.state, {super.key, this.unsentOnly = false});

  final AppState state;

  /// All a cashier gets to see: enough to send them or settle a refused one.
  final bool unsentOnly;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  late bool _onlyWaiting = widget.unsentOnly;

  AppState get state => widget.state;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _send(BuildContext context) async {
    await state.sync(retryRefused: true);
    if (!context.mounted) return;
    final left = state.waiting.length;
    say(
      context,
      left == 0
          ? 'Semua penjualan sudah terkirim.'
          : state.signedOut
          ? 'Sesi berakhir. Masuk lagi untuk mengirim.'
          : !state.online
          ? 'Server belum bisa dihubungi.'
          : '$left penjualan belum bisa terkirim. Lihat alasannya di daftar.',
    );
  }

  Future<void> _discard(BuildContext context, StoredSale sale) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus penjualan ini?'),
        content: Text(
          '${sale.receipt.number} senilai ${rupiah(sale.receipt.total)} '
          'tidak akan pernah tercatat di server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (sure ?? false) await state.discard(sale);
  }

  List<StoredSale> get _shown {
    final term = _search.text.trim().toLowerCase();
    return [
      for (final sale in state.sales)
        if ((!_onlyWaiting || sale.status != SaleStatus.synced) &&
            (term.isEmpty ||
                sale.receipt.number.toLowerCase().contains(term) ||
                sale.receipt.order.toLowerCase().contains(term) ||
                sale.receipt.method.toLowerCase().contains(term) ||
                sale.receipt.lines.any(
                  (line) => line.name.toLowerCase().contains(term),
                )))
          sale,
    ];
  }

  @override
  Widget build(BuildContext context) => widget.unsentOnly
      ? Scaffold(
          appBar: AppBar(title: const Text('Belum terkirim')),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: state,
              builder: (context, _) => _transactions(context),
            ),
          ),
        )
      : _withSummary();

  Widget _withSummary() => DefaultTabController(
    length: 2,
    // Unsent sales are what the cashier comes here for first.
    initialIndex: state.waiting.isEmpty ? 0 : 1,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Penjualan'),
        bottom: TabBar(
          labelColor: Colors.white,
          unselectedLabelColor: PosColors.foam,
          indicatorColor: Colors.white,
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelStyle: type(14, 600),
          unselectedLabelStyle: type(14, 500),
          tabs: const [
            Tab(text: 'Ringkasan'),
            Tab(text: 'Transaksi'),
          ],
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: state,
          builder: (context, _) => TabBarView(
            children: [SummaryView(state), _transactions(context)],
          ),
        ),
      ),
    ),
  );

  Widget _transactions(BuildContext context) {
    if (widget.unsentOnly && state.waiting.isEmpty) {
      return const Center(child: Text('Semua penjualan sudah terkirim.'));
    }
    if (state.sales.isEmpty) {
      return const Center(child: Text('Belum ada penjualan di HP ini.'));
    }
    final now = DateTime.now();
    final shown = _shown;
    final waiting = state.waiting.length;

    return CustomScrollView(
      key: const PageStorageKey('transactions'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          sliver: SliverList.list(
            children: [
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nomor struk atau produk',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
              if (waiting > 0) ...[
                const SizedBox(height: 12),
                FilledButton.tonal(
                  onPressed: state.syncing
                      ? null
                      : () => unawaited(_send(context)),
                  child: BusyLabel(
                    state.syncing
                        ? 'Mengirim…'
                        : 'Kirim $waiting penjualan sekarang',
                    busy: state.syncing,
                  ),
                ),
              ],
              if (!widget.unsentOnly && (waiting > 0 || _onlyWaiting)) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilterChip(
                    label: const Text('Belum terkirim saja'),
                    selected: _onlyWaiting,
                    onSelected: (on) => setState(() => _onlyWaiting = on),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (shown.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(48),
              child: Text(
                'Tidak ada penjualan yang cocok.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        SliverList.builder(
          itemCount: shown.length,
          itemBuilder: (context, index) {
            final sale = shown[index];
            final newDay =
                index == 0 ||
                !DateUtils.isSameDay(sale.soldAt, shown[index - 1].soldAt);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (newDay)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Text(_day(sale.soldAt, now), style: type(13, 600)),
                  ),
                _tile(context, sale),
              ],
            );
          },
        ),
      ],
    );
  }

  String _day(DateTime day, DateTime now) {
    if (DateUtils.isSameDay(day, now)) return 'Hari ini';
    if (DateUtils.isSameDay(day, DateUtils.addDaysToDate(now, -1))) {
      return 'Kemarin';
    }
    return tanggalJam(day).split(' ').first;
  }

  Widget _tile(BuildContext context, StoredSale sale) {
    final colors = Theme.of(context).colorScheme;
    final refused = sale.status == SaleStatus.refused;
    final receipt = sale.receipt;
    final lines = receipt.lines;
    final (icon, color) = switch (sale.status) {
      SaleStatus.synced => (Icons.cloud_done_outlined, colors.primary),
      SaleStatus.refused => (Icons.error_outline, colors.error),
      _ => (Icons.cloud_upload_outlined, PosColors.amber),
    };

    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(20, 4, 12, 4),
      tileColor: Colors.white,
      shape: const Border(bottom: BorderSide(color: PosColors.line)),
      leading: Icon(
        icon,
        color: color,
        semanticLabel: refused
            ? 'Ditolak'
            : sale.status == SaleStatus.synced
            ? 'Terkirim'
            : 'Belum terkirim',
      ),
      title: Text(
        lines.isEmpty
            ? receipt.number
            : lines
                  .map((l) => l.qty == 1 ? l.name : '${l.qty}x ${l.name}')
                  .join(', '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: type(14, 600),
      ),
      subtitle: Text(
        [
          '${tanggalJam(sale.soldAt).split(' ').last}, ${receipt.method}, '
              '${receipt.number}',
          ?switch (sale.status) {
            SaleStatus.synced => null,
            SaleStatus.refused => 'Ditolak: ${sale.error}',
            _ => sale.error ?? 'Menunggu dikirim',
          },
        ].join('\n'),
        style: type(12, 400, height: 1.4, color: PosColors.muted),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            rupiah(sale.receipt.total),
            style: type(14, 700, color: PosColors.ink),
          ),
          if (refused)
            IconButton(
              tooltip: 'Hapus penjualan',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => unawaited(_discard(context, sale)),
            ),
        ],
      ),
      onTap: () => unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReceiptScreen(state, sale.clientId),
          ),
        ),
      ),
    );
  }
}
