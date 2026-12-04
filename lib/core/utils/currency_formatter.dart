import 'package:intl/intl.dart';

final NumberFormat _idDecimal = NumberFormat('#,##0', 'id_ID');

/// Formats integer Rupiah amount -> "Rp 10.000" (or "-Rp 10.000").
/// Strictly accepts `int` per engineering guardrail #3 (no doubles for currency).
String formatRupiah(int amount) {
  if (amount < 0) {
    return '-Rp ${_idDecimal.format(amount.abs())}';
  }
  return 'Rp ${_idDecimal.format(amount)}';
}

/// Formats integer without currency prefix -> "10.000".
String formatNumber(int value) {
  return _idDecimal.format(value);
}

/// Parses digits from formatted Rupiah/number string into `int` (returns 0 if empty/invalid).
int parseRupiahInput(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}
