import 'package:intl/intl.dart';

/// Formats monetary values in Indian number system with ₹ symbol.
class CurrencyFormatter {
  CurrencyFormatter._();

  static final _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final _inrFormatNoDecimal = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  /// ₹1,23,456.78
  static String format(num? amount) {
    if (amount == null) return '₹0.00';
    return _inrFormat.format(amount);
  }

  /// ₹1,23,456  (no decimals — for display in cards)
  static String formatCompact(num? amount) {
    if (amount == null) return '₹0';
    return _inrFormatNoDecimal.format(amount);
  }

  /// Returns just the formatted number without symbol: 1,23,456.78
  static String formatNumber(num? amount) {
    if (amount == null) return '0.00';
    return _inrFormat.format(amount).replaceFirst('₹', '').trim();
  }
}
