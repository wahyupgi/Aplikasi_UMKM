import 'package:intl/intl.dart';

/// Utilitas pemformatan dan parsing mata uang Rupiah (integer bulat).
abstract final class CurrencyFormatter {
  static final NumberFormat _decimalFormat = NumberFormat('#,##0', 'id_ID');

  /// Mengubah nilai integer Rupiah menjadi format `Rp20.000`, `Rp0`, atau `-Rp5.000`.
  static String format(int amount, {bool withPrefix = true}) {
    final isNegative = amount < 0;
    final formattedNumber = _decimalFormat.format(amount.abs());
    if (!withPrefix) {
      return isNegative ? '-$formattedNumber' : formattedNumber;
    }
    return isNegative ? '-Rp$formattedNumber' : 'Rp$formattedNumber';
  }

  /// Mengubah teks input Rupiah (mis. `Rp 20.000` atau `20.000`) menjadi integer.
  static int parse(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 0;

    final isNegative = trimmed.startsWith('-');
    final digitsOnly = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return 0;

    final value = int.parse(digitsOnly);
    return isNegative ? -value : value;
  }
}
