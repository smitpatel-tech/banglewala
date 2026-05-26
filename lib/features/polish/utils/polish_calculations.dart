/// Polish section business calculations.
/// All weights in GRAMS unless stated otherwise.
/// This file contains only pure computation — no Flutter imports.

/// All supported bangle sizes across the system.
const List<String> kAllBangleSizes = ['2/2', '2/4', '2/6', '2/8', '2/10'];

// ─── Weight → Sets conversion ─────────────────────────────────────────────────

/// Given a total weight in grams and the average weight per set (also grams),
/// returns the estimated number of complete sets (floor division).
int estimateSetsFromWeight({
  required double weightGrams,
  required double avgWeightPerSetGrams,
}) {
  if (avgWeightPerSetGrams <= 0) return 0;
  return (weightGrams / avgWeightPerSetGrams).floor();
}

/// Returns the avg weight per set for a specific size, from a design's
/// [avgWeightPerSet] map (stored in grams per complete set).
double avgWeightForSize(Map<String, double> avgWeightPerSet, String size) {
  return avgWeightPerSet[size] ?? 0.0;
}

// ─── Carry + Rejection calculation ───────────────────────────────────────────

/// Result of a carry+rejection calculation for receive-work flow.
class PolishReceiveCalc {
  const PolishReceiveCalc({
    required this.totalBanglesExpected,
    required this.rejectionBangles,
    required this.piecesPerSet,
    required this.givenWeightGrams,
  });

  final int totalBanglesExpected;
  final int rejectionBangles;
  final int piecesPerSet;
  final double givenWeightGrams;

  int get validBangles => (totalBanglesExpected - rejectionBangles).clamp(0, totalBanglesExpected);
  int get payableCompleteSets => piecesPerSet > 0 ? validBangles ~/ piecesPerSet : 0;
  int get carryBangles        => piecesPerSet > 0 ? validBangles % piecesPerSet  : 0;

  /// Rejection weight is proportional to rejected bangles out of total expected.
  double get rejectionWeightGrams {
    if (totalBanglesExpected <= 0) return 0;
    return (rejectionBangles / totalBanglesExpected) * givenWeightGrams;
  }
}

/// Build a [PolishReceiveCalc] from raw inputs.
PolishReceiveCalc buildReceiveCalc({
  required int setsGiven,
  required int carryBanglesGiven,
  required int rejectionBangles,
  required int piecesPerSet,
  required double givenWeightGrams,
}) {
  final totalExpected = (setsGiven * piecesPerSet) + carryBanglesGiven;
  return PolishReceiveCalc(
    totalBanglesExpected: totalExpected,
    rejectionBangles:     rejectionBangles.clamp(0, totalExpected),
    piecesPerSet:         piecesPerSet,
    givenWeightGrams:     givenWeightGrams,
  );
}

// ─── Default received weight (4% polishing loss) ──────────────────────────────

/// Returns the default received weight after applying 4% standard polishing loss.
double defaultReceivedWeight(double givenWeightGrams) {
  return givenWeightGrams * 0.96;
}

double polishingLoss(double givenWeightGrams, double receivedWeightGrams) {
  return givenWeightGrams - receivedWeightGrams;
}

// ─── Hisab month helpers ──────────────────────────────────────────────────────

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
