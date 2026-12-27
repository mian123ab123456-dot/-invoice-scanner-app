import '../l10n/urdu_text.dart';

int? _parse(String input, int places) {
  final s = latinDigits(input).replaceAll(RegExp(r'[,٬\s]'), '')
      .replaceAll('٫', '.');
  final m = RegExp('^(\\d{0,10})(?:\\.(\\d{0,$places}))?\$').firstMatch(s);
  if (m == null) return null;
  final whole = m[1]!, frac = m[2] ?? '';
  if (whole.isEmpty && frac.isEmpty) return null;
  var scale = 1;
  for (var i = 0; i < places; i++) {
    scale *= 10;
  }
  return int.parse(whole.isEmpty ? '0' : whole) * scale +
      int.parse(frac.padRight(places, '0'));
}

/// "1,234.50" -> 123450. Null if invalid.
int? parsePaisa(String s) => _parse(s, 2);

/// "1.25" -> 1250. Null if invalid.
int? parseQty(String s) => _parse(s, 3);

String formatPaisa(int paisa, {bool symbol = true}) {
  final a = paisa.abs();
  final rupees = (a ~/ 100)
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  final rest = a % 100 == 0 ? '' : '.${(a % 100).toString().padLeft(2, '0')}';
  return '${paisa < 0 ? '-' : ''}${symbol ? 'Rs ' : ''}$rupees$rest';
}

String formatQty(int milli) {
  final a = milli.abs();
  final frac = (a % 1000)
      .toString()
      .padLeft(3, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '${milli < 0 ? '-' : ''}${a ~/ 1000}${frac.isEmpty ? '' : '.$frac'}';
}
