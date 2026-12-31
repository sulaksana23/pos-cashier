import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/api.dart';
import '../theme.dart';
import '../widgets/cart_mark.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen(this.state, {super.key});

  final AppState state;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final _server = TextEditingController(text: widget.state.server);
  late final _email = TextEditingController(text: widget.state.lastEmail);
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();

  /// Set once per phone, so it only takes up room when it is missing or wrong.
  late bool _editServer = widget.state.server.isEmpty;
  bool _busy = false;
  bool _hidden = true;
  bool _checked = false;
  String? _error;

  @override
  void dispose() {
    _server.dispose();
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() {
        _checked = true;
        _error = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final navigator = Navigator.of(context);
    try {
      await widget.state.signIn(_server.text, _email.text, _password.text);
      TextInput.finishAutofillContext();
      // Opened again from the cashier screen after the session ended.
      if (mounted && navigator.canPop()) navigator.pop();
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = reasonOf(error);
        if (error is Unreachable || error is FormatException) {
          _editServer = true;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _forgot() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Lupa password?'),
      content: const Text(
        'Minta admin toko mengganti password Anda di menu Pengguna pada POS web, '
        'lalu masuk dengan password yang baru.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final again = Navigator.of(context).canPop();
    final wide = MediaQuery.sizeOf(context).width >= 840;

    return Scaffold(
      backgroundColor: PosColors.deep,
      appBar: again ? AppBar() : null,
      body: AnnotatedRegion(
        value: SystemUiOverlayStyle.light,
        child: SafeArea(
          bottom: false,
          child: wide
              ? Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: _welcome(again, large: true),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: Colors.white,
                        child: Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(32),
                            child: _form(),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: IntrinsicHeight(
                        child: Column(
                          children: [
                            _welcome(again),
                            Expanded(
                              child: Appear(
                                rise: 48,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    28,
                                    24,
                                    16,
                                  ),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(28),
                                    ),
                                  ),
                                  alignment: Alignment.topCenter,
                                  child: _form(),
                                ),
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

  Widget _welcome(bool again, {bool large = false}) {
    final greeting = switch (DateTime.now().hour) {
      >= 4 && < 11 => 'Selamat pagi',
      >= 11 && < 15 => 'Selamat siang',
      >= 15 && < 18 => 'Selamat sore',
      _ => 'Selamat malam',
    };
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          again ? 'Masuk lagi' : greeting,
          style: type(large ? 28 : 22, 700, height: 1.2, color: Colors.white),
        ),
        const SizedBox(height: 6),
        Text(
          again
              ? 'Sesi Anda berakhir. Penjualan yang tertunda aman di perangkat ini.'
              : 'Masuk untuk mulai berjualan.',
          style: type(large ? 16 : 14, 400, height: 1.4, color: PosColors.foam),
        ),
      ],
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: large ? 440 : 468),
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, again ? 0 : 24, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (large) ...[
              const CartMark(size: 150),
              const SizedBox(height: 40),
              words,
            ] else
              Row(
                children: [
                  Expanded(child: words),
                  const SizedBox(width: 16),
                  const CartMark(size: 84),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _form() {
    final noEmail = _checked && _email.text.trim().isEmpty;
    final noPassword = _checked && _password.text.isEmpty;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error case final error?)
              Appear(
                key: ValueKey(error),
                child: Semantics(
                  liveRegion: true,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 20),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDECEF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: PosColors.rose),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(error, style: type(13, 500, height: 1.4)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (_editServer)
              _field(
                key: const ValueKey('server'),
                label: 'Alamat server',
                child: TextField(
                  controller: _server,
                  enabled: !_busy,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    hintText: '192.168.1.10:8003',
                    helperText: 'Sama dengan alamat POS di browser',
                    prefixIcon: Icon(Icons.dns_outlined),
                  ),
                ),
              ),
            _field(
              key: const ValueKey('email'),
              label: 'Email',
              child: TextField(
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                autocorrect: false,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _passwordFocus.requestFocus(),
                decoration: InputDecoration(
                  hintText: 'nama@toko.com',
                  prefixIcon: const Icon(Icons.mail_outline),
                  errorText: noEmail ? 'Isi email Anda.' : null,
                ),
              ),
            ),
            _field(
              key: const ValueKey('password'),
              label: 'Password',
              child: TextField(
                controller: _password,
                focusNode: _passwordFocus,
                enabled: !_busy,
                obscureText: _hidden,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Password akun Anda',
                  prefixIcon: const Icon(Icons.lock_outline),
                  errorText: noPassword ? 'Isi password Anda.' : null,
                  suffixIcon: IconButton(
                    tooltip: _hidden
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    icon: Icon(
                      _hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      color: PosColors.muted,
                    ),
                    onPressed: () => setState(() => _hidden = !_hidden),
                  ),
                ),
              ),
            ),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: BusyLabel(_busy ? 'Memeriksa…' : 'Masuk', busy: _busy),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: _forgot, child: const Text('Lupa password?')),
            if (!_editServer) ...[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.dns_outlined,
                    size: 18,
                    color: PosColors.muted,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      Uri.tryParse(widget.state.server)?.authority ??
                          widget.state.server,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type(13, 400, color: PosColors.muted),
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _editServer = true),
                    child: const Text('Ganti server'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _field({
    required Key key,
    required String label,
    required Widget child,
  }) => Padding(
    key: key,
    padding: const EdgeInsets.only(bottom: 18),
    child: MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: type(13, 600)),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
}
