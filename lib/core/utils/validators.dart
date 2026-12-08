import '../constants/app_constants.dart';
import 'currency_formatter.dart';

/// Kumpulan fungsi validasi input murni dalam Bahasa Indonesia.
abstract final class Validators {
  static String? requiredText(String? value, {String fieldName = 'Kolom ini'}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  static String? nonNegativeCurrency(
    String? value, {
    String fieldName = 'Nominal',
    bool allowZero = true,
  }) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = CurrencyFormatter.parse(value);
    if (parsed < 0) {
      return '$fieldName tidak boleh negatif';
    }
    if (!allowZero && parsed == 0) {
      return '$fieldName harus lebih dari Rp0';
    }
    return null;
  }

  static String? sixDigitPin(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.length != AppConstants.pinLength ||
        !RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      return 'PIN harus terdiri dari 6 digit angka';
    }
    return null;
  }

  static bool isValidDiscount({required int subtotal, required int discount}) {
    return discount >= 0 && discount <= subtotal;
  }
}
