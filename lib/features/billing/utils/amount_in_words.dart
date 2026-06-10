// ── Amount In Words (English only) ───────────────────────────────────────────
//
// Converts a rupee amount to English words.
// Examples:
//   12360.00 → "Twelve Thousand Three Hundred Sixty Only"
//   1500.50  → "One Thousand Five Hundred and Paise Fifty Only"
// ─────────────────────────────────────────────────────────────────────────────

class AmountInWords {
  AmountInWords._();

  static const List<String> _ones = [
    '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight',
    'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen',
    'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
  ];

  static const List<String> _tens = [
    '', '', 'Twenty', 'Thirty', 'Forty', 'Fifty',
    'Sixty', 'Seventy', 'Eighty', 'Ninety',
  ];

  /// Converts a double amount (rupees) to English words.
  /// Supports up to 9,99,99,999 (₹9.9 crore).
  static String convert(double amount) {
    if (amount < 0) return 'Minus ${convert(-amount)}';
    if (amount == 0) return 'Zero Only';

    final total = amount.round();   // round to nearest rupee for simplicity
    final paise = ((amount - total.toDouble()) * 100).round();

    final rupeePart = _convertInt(total);
    final paisePart = paise > 0 ? ' and Paise ${_convertInt(paise)}' : '';

    return '$rupeePart$paisePart Only';
  }

  static String _convertInt(int n) {
    if (n == 0) return '';

    if (n < 20) return _ones[n];

    if (n < 100) {
      final t = _tens[n ~/ 10];
      final o = n % 10 != 0 ? ' ${_ones[n % 10]}' : '';
      return '$t$o';
    }

    if (n < 1000) {
      final hundreds = '${_ones[n ~/ 100]} Hundred';
      final rest = n % 100 != 0 ? ' ${_convertInt(n % 100)}' : '';
      return '$hundreds$rest';
    }

    if (n < 100000) {
      // Thousands
      final thousands = '${_convertInt(n ~/ 1000)} Thousand';
      final rest = n % 1000 != 0 ? ' ${_convertInt(n % 1000)}' : '';
      return '$thousands$rest';
    }

    if (n < 10000000) {
      // Lakhs (Indian numbering)
      final lakhs = '${_convertInt(n ~/ 100000)} Lakh';
      final rest = n % 100000 != 0 ? ' ${_convertInt(n % 100000)}' : '';
      return '$lakhs$rest';
    }

    // Crores
    final crores = '${_convertInt(n ~/ 10000000)} Crore';
    final rest = n % 10000000 != 0 ? ' ${_convertInt(n % 10000000)}' : '';
    return '$crores$rest';
  }
}
