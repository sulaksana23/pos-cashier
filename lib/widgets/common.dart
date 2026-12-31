import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../data/api.dart';
import '../logic/money.dart';
import '../theme.dart';
import 'motion.dart';

/// What to tell the cashier when a request fails.
String reasonOf(Object error) => switch (error) {
  Refused(:final message) => message,
  FormatException(:final message) => message,
  Unreachable() =>
    'Server tidak bisa dihubungi. Periksa Wi-Fi dan alamat server.',
  SignedOut() => 'Sesi berakhir. Masuk lagi untuk melanjutkan.',
  _ => 'Terjadi kesalahan. Coba lagi.',
};

void say(BuildContext context, String message, {VoidCallback? undo}) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
          persist: false,
          action: undo == null
              ? null
              : SnackBarAction(
                  label: 'Urungkan',
                  textColor: PosColors.foam,
                  onPressed: undo,
                ),
        ),
      );

/// A white card that holds one group of facts.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: PosColors.line),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    ),
  );
}

class AmountRow extends StatelessWidget {
  const AmountRow(
    this.label,
    this.amount, {
    super.key,
    this.strong = false,
    this.rolls = false,
  });

  final String label;
  final int amount;
  final bool strong;

  /// Counts to a new amount instead of jumping.
  final bool rolls;

  @override
  Widget build(BuildContext context) {
    final size = strong ? 17.0 : 14.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: type(strong ? 15 : 14, strong ? 600 : 400),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FittedBox(
              alignment: Alignment.centerRight,
              fit: BoxFit.scaleDown,
              child: rolls
                  ? RollingAmount(amount, style: type(size, strong ? 700 : 500))
                  : Text(rupiah(amount), style: type(size, strong ? 700 : 500)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Adds the thousands dots while typing.
class RupiahFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue now,
  ) {
    final digits = now.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
    if (digits.length > 10) return old;
    final text = ribuan(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class RupiahField extends StatelessWidget {
  const RupiahField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.errorText,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: TextInputType.number,
    inputFormatters: [RupiahFormatter()],
    onChanged: onChanged,
    decoration: InputDecoration(
      labelText: label,
      prefixText: 'Rp ',
      errorText: errorText,
      errorMaxLines: 3,
    ),
  );
}
