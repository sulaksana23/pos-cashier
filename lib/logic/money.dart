String _group(int value) => value.abs().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => '.',
);

String rupiah(int value) => '${value < 0 ? '- ' : ''}Rp ${_group(value)}';

String ribuan(int value) => '${value < 0 ? '-' : ''}${_group(value)}';

/// Reads what was typed in a rupiah field, such as "15.000".
int parseRupiah(String text) =>
    int.tryParse(text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

String tanggalJam(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  final t = time.toLocal();
  return '${two(t.day)}/${two(t.month)}/${t.year} ${two(t.hour)}:${two(t.minute)}';
}

/// Short enough for a chart: "950", "45 rb", "1,2 jt".
String ringkas(int value) {
  if (value < 1000) return '$value';
  if (value < 1000000) return '${value ~/ 1000} rb';
  final tenths = value ~/ 100000;
  final rest = tenths % 10;
  return '${_group(tenths ~/ 10)}${rest == 0 ? '' : ',$rest'} jt';
}
