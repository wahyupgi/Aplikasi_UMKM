import 'package:intl/intl.dart';

/// Utilitas pemformatan tanggal dan waktu Indonesia (`id_ID`).
abstract final class DateFormatter {
  static const String _locale = 'id_ID';

  /// Contoh hasil: `08 Desember 2026`
  static String formatFullDate(DateTime date) {
    return DateFormat('dd MMMM yyyy', _locale).format(date);
  }

  /// Contoh hasil: `08 Des 2026`
  static String formatShortDate(DateTime date) {
    return DateFormat('dd MMM yyyy', _locale).format(date);
  }

  /// Contoh hasil: `08 Desember 2026 | 10:30`
  static String formatDateTime(DateTime date) {
    return '${formatFullDate(date)} | ${DateFormat('HH:mm', _locale).format(date)}';
  }

  /// Contoh hasil: `2026-12-08` (untuk kolom `business_date` SQLite)
  static String toIsoDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Timestamp ISO-8601 UTC yang konsisten untuk audit dan database.
  static String nowIsoUtc() => DateTime.now().toUtc().toIso8601String();
}
