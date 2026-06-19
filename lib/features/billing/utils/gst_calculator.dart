// ── GST Calculator ───────────────────────────────────────────────────────────
//
// Business rule:
//   If customer is in Gujarat (intrastate): CGST 1.5% + SGST 1.5%
//   If customer is outside Gujarat (interstate): IGST 3%
//   Total GST rate is always 3% for bangles (HSN 7117)
// ─────────────────────────────────────────────────────────────────────────────

class GstBreakdown {
  final double subtotal;      // raw sum of items
  final double discount;     // flat discount applied before GST
  final double taxableValue; // subtotal - discount (GST base)
  final double cgst;         // 1.5% of taxableValue (intrastate)
  final double sgst;         // 1.5% of taxableValue (intrastate)
  final double igst;         // 3.0% of taxableValue (interstate)
  final double grandTotal;
  final bool isInterstate;

  const GstBreakdown({
    required this.subtotal,
    this.discount = 0,
    required this.taxableValue,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.grandTotal,
    required this.isInterstate,
  });

  /// Total GST regardless of type
  double get totalGst => isInterstate ? igst : (cgst + sgst);
}

class GstCalculator {
  static const double gstRate       = 3.0;  // 3% total
  static const double cgstRate      = 1.5;  // 1.5% CGST
  static const double sgstRate      = 1.5;  // 1.5% SGST
  static const String defaultHsn    = '7117'; // Imitation jewellery

  GstCalculator._();

  /// Calculates full GST breakdown for a given subtotal.
  /// [discount] is a flat amount deducted from subtotal before GST is applied.
  /// [isInterstate] = true → IGST 3%; false → CGST 1.5% + SGST 1.5%
  static GstBreakdown calculate({
    required double subtotal,
    required bool isInterstate,
    double discount = 0,
  }) {
    final taxableValue = _round((subtotal - discount).clamp(0, double.infinity));
    final cgst = isInterstate ? 0.0 : _round(taxableValue * cgstRate / 100);
    final sgst = isInterstate ? 0.0 : _round(taxableValue * sgstRate / 100);
    final igst = isInterstate ? _round(taxableValue * gstRate / 100) : 0.0;
    final grandTotal = taxableValue + cgst + sgst + igst;

    return GstBreakdown(
      subtotal:     subtotal,
      discount:     discount,
      taxableValue: taxableValue,
      cgst:         cgst,
      sgst:         sgst,
      igst:         igst,
      grandTotal:   _round(grandTotal),
      isInterstate: isInterstate,
    );
  }

  /// Per-item GST amount for a taxable amount.
  static double itemGst(double taxableAmount) =>
      _round(taxableAmount * gstRate / 100);

  /// Per-item total (taxable + GST).
  static double itemTotal(double taxableAmount) =>
      _round(taxableAmount + itemGst(taxableAmount));

  static double _round(double v) => double.parse(v.toStringAsFixed(2));
}
