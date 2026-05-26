/// Gold section business calculations.
/// All weights in GRAMS unless stated otherwise.

/// Gold weight gain: after gold plating, each kg gains 90g (9% increase).
const double kGoldWeightGainPerKg = 90.0; // grams per kg

/// Polished bangle weight is 4% less than raw weight.
const double kPolishWeightReductionFactor = 0.96;

/// Gold weight gain factor: polished weight × 1.09 = expected golded weight.
const double kGoldWeightGainFactor = 1.09;

// ─── Hisab month helpers (re-exported for convenience) ────────────────────────

/// Format a [DateTime] to a hisab-month string like '2025-05'.
String toHisabMonth(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  return '${date.year}-$m';
}

/// Parse a hisab month string '2025-05' to (year, month) record.
(int year, int month) parseHisabMonth(String hisabMonth) {
  final parts = hisabMonth.split('-');
  if (parts.length < 2) return (DateTime.now().year, DateTime.now().month);
  return (int.tryParse(parts[0]) ?? DateTime.now().year,
          int.tryParse(parts[1]) ?? DateTime.now().month);
}

// ─── Weight calculations ──────────────────────────────────────────────────────

/// Given weight is 4% less than raw weight (polishing loss already applied).
/// Returns the default polished weight for a raw weight.
double polishedFromRaw(double rawWeightGrams) {
  return rawWeightGrams * kPolishWeightReductionFactor;
}

/// Expected weight after gold plating: polished weight + 90g per kg.
/// i.e., polished weight × 1.09.
double expectedGoldedWeight(double polishedWeightGrams) {
  return polishedWeightGrams * kGoldWeightGainFactor;
}

// ─── Amount calculation ───────────────────────────────────────────────────────

/// Gold karigar payment = (received weight in kg) × rate per kg.
double goldAmountPayable({
  required double receivedWeightGrams,
  required double ratePerKg,
}) {
  return (receivedWeightGrams / 1000.0) * ratePerKg;
}

// ─── All bangle sizes ─────────────────────────────────────────────────────────

/// All supported bangle sizes across the system.
const List<String> kAllBangleSizes = ['2/2', '2/4', '2/6', '2/8', '2/10'];
