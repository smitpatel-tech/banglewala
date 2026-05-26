class MetalLedgerEntry {
  final String id;
  final DateTime date;
  final double weightKg;
  final bool isCredit; // true if metal was issued (balance goes up), false if metal given for work (balance goes down)
  final String description;
  final String? notes;

  const MetalLedgerEntry({
    required this.id,
    required this.date,
    required this.weightKg,
    required this.isCredit,
    required this.description,
    this.notes,
  });
}
