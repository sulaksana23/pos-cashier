import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'history_screen.dart';
import 'intro_screen.dart';

/// Who is signed in, where, and how the phone stands with the server.
class AccountScreen extends StatelessWidget {
  const AccountScreen(this.state, {super.key});

  final AppState state;

  Future<void> _refresh(BuildContext context) async {
    await state.sync();
    if (!context.mounted) return;
    say(
      context,
      state.signedOut
          ? 'Sesi berakhir. Masuk lagi untuk memperbarui data.'
          : state.online
          ? 'Produk dan stok sudah yang terbaru.'
          : 'Server tidak bisa dihubungi. Data terakhir tetap dipakai.',
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final waiting = state.waiting.length;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: Text(
          waiting == 0
              ? 'Anda perlu internet dan password untuk masuk lagi.'
              : '$waiting penjualan belum terkirim. Penjualan itu tetap di HP ini '
                    'dan baru terkirim setelah akun yang sama masuk lagi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (sure ?? false) await state.signOut();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Akun')),
    body: ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final catalog = state.catalog;
        if (catalog == null) return const SizedBox();
        final connected = state.online && !state.signedOut;
        final waiting = state.waiting.length;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: PosColors.mist,
                      child: Text(
                        catalog.userName.isEmpty
                            ? '?'
                            : catalog.userName.characters.first.toUpperCase(),
                        textScaler: TextScaler.noScaling,
                        style: type(20, 700, color: PosColors.deep),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(catalog.userName, style: type(17, 700)),
                          Text(
                            '${catalog.storeName}, ${catalog.branch}',
                            style: type(14, 400, color: PosColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Panel(
                  child: Material(
                    type: MaterialType.transparency,
                    child: Column(
                      children: [
                        _row(
                          connected
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_off_outlined,
                          connected ? 'Terhubung ke server' : 'Tidak terhubung',
                          state.server,
                          connected ? PosColors.teal : PosColors.amber,
                        ),
                        const Divider(height: 1),
                        _row(
                          Icons.inventory_2_outlined,
                          '${catalog.products.length} produk di HP ini',
                          state.catalogAt == null
                              ? ''
                              : 'Diperbarui ${tanggalJam(state.catalogAt!)}',
                          PosColors.teal,
                        ),
                        const Divider(height: 1),
                        _row(
                          onTap: waiting == 0
                              ? null
                              : () => unawaited(
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) => HistoryScreen(
                                        state,
                                        unsentOnly: true,
                                      ),
                                    ),
                                  ),
                                ),
                          Icons.receipt_long_outlined,
                          waiting == 0
                              ? 'Semua penjualan terkirim'
                              : '$waiting penjualan belum terkirim',
                          waiting == 0
                              ? ''
                              : 'Ketuk untuk melihat dan mengirim',
                          waiting == 0 ? PosColors.teal : PosColors.amber,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: state.syncing || state.signedOut
                      ? null
                      : () => unawaited(_refresh(context)),
                  child: BusyLabel(
                    state.syncing ? 'Memperbarui…' : 'Perbarui data',
                    busy: state.syncing,
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) =>
                            IntroScreen(onDone: () => Navigator.pop(context)),
                      ),
                    ),
                  ),
                  child: const Text('Lihat pengenalan aplikasi'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => unawaited(_signOut(context)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PosColors.rose,
                  ),
                  child: const Text('Keluar'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _row(
    IconData icon,
    String title,
    String detail,
    Color color, {
    VoidCallback? onTap,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: type(14, 600)),
                if (detail.isNotEmpty)
                  Text(detail, style: type(12, 400, color: PosColors.muted)),
              ],
            ),
          ),
          if (onTap != null)
            const Icon(Icons.chevron_right, color: PosColors.muted),
        ],
      ),
    ),
  );
}
