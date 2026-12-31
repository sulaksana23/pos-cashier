import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../logic/money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

/// Opens and closes the cash drawer. Needs the server.
class ShiftScreen extends StatefulWidget {
  const ShiftScreen(this.state, {super.key});

  final AppState state;

  @override
  State<ShiftScreen> createState() => _ShiftScreenState();
}

class _ShiftScreenState extends State<ShiftScreen> {
  final _amount = TextEditingController();
  Map<String, dynamic>? _shift;
  bool _loaded = false;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_run(() async {}));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (mounted) {
      setState(() {
        _busy = true;
        _error = null;
      });
    }
    try {
      await action();
      final shift = await widget.state.shift();
      if (mounted) {
        setState(() {
          _shift = shift;
          _loaded = true;
        });
      }
    } on Exception catch (error) {
      if (mounted) setState(() => _error = reasonOf(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() => _run(() async {
    final amount = parseRupiah(_amount.text);
    final shift = _shift;
    if (shift == null) {
      await widget.state.openShift(amount);
      if (mounted) say(context, 'Shift dibuka.');
    } else {
      final difference = await widget.state.closeShift(
        shift['id'] as int,
        amount,
      );
      if (mounted) {
        say(
          context,
          difference == 0
              ? 'Shift ditutup. Uang di laci sesuai.'
              : 'Shift ditutup. Uang di laci ${difference > 0 ? 'lebih' : 'kurang'} ${rupiah(difference.abs())}.',
        );
      }
    }
    _amount.clear();
  });

  Widget _status(Map<String, dynamic>? shift) => Panel(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: shift == null
                ? PosColors.amberMist
                : PosColors.mist,
            child: Icon(
              shift == null ? Icons.lock_outline : Icons.lock_open_outlined,
              color: shift == null ? PosColors.amber : PosColors.deep,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shift == null ? 'Belum ada shift' : 'Shift sedang berjalan',
                  style: type(16, 700),
                ),
                if (shift != null)
                  Text(
                    'Dibuka ${shift['opened_at']}\n'
                    'Uang awal ${rupiah(shift['opening_cash'] as int)}',
                    style: type(13, 400, height: 1.45, color: PosColors.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shift = _shift;

    return Scaffold(
      appBar: AppBar(title: const Text('Shift kasir')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: LinearProgressIndicator(),
                  ),
                if (_loaded) ...[
                  Appear(key: ValueKey(shift?['id']), child: _status(shift)),
                  const SizedBox(height: 20),
                  Text(
                    shift == null
                        ? 'Hitung uang di laci sebelum mulai berjualan.'
                        : 'Hitung semua uang di laci, lalu tutup shift.',
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 20),
                  RupiahField(
                    controller: _amount,
                    label: shift == null ? 'Uang awal di laci' : 'Uang di laci',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy || _amount.text.isEmpty
                        ? null
                        : () => unawaited(_submit()),
                    child: Text(shift == null ? 'Buka shift' : 'Tutup shift'),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  if (!_loaded)
                    TextButton(
                      onPressed: () => unawaited(_run(() async {})),
                      child: const Text('Coba lagi'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
