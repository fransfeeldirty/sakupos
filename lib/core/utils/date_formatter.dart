import 'package:intl/intl.dart';

/// Formats `YYYY-MM-DD` for SQLite `expenses.expense_date` & filtering.
String toIsoDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Formats `YYYYMMDD` for invoice numbers `INV-YYYYMMDD-NNN`.
String toCompactDate(DateTime dt) {
  final y = dt.year.toString().padLeft(4, '0');
  final m = dt.month.toString().padLeft(2, '0');
  final d = dt.day.toString().padLeft(2, '0');
  return '$y$m$d';
}

/// e.g. "04 Des 2026"
String formatTanggalId(DateTime dt) {
  return DateFormat('dd MMM yyyy', 'id_ID').format(dt);
}

/// e.g. "04 Des 2026, 14:35"
String formatTanggalWaktuId(DateTime dt) {
  return DateFormat('dd MMM yyyy, HH:mm', 'id_ID').format(dt);
}

/// e.g. "14:35"
String formatWaktu(DateTime dt) {
  return DateFormat('HH:mm', 'id_ID').format(dt);
}

/// Parses `YYYY-MM-DD` string into local DateTime.
DateTime? tryParseIsoDate(String value) {
  final parts = value.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  return DateTime(y, m, d);
}
