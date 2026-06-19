// ── Domain enums ──────────────────────────────────────────────────────────────
//
// Replaces magic string literals throughout the codebase.
// Use `.value` to get the DB string; use `BatchStage.fromString()` to parse.
// ─────────────────────────────────────────────────────────────────────────────

/// Manufacturing stages, in pipeline order.
enum BatchStage {
  rawBangles,
  polish,
  gold,
  mena,
  packaging,
  inventory;

  /// The string value stored in the database `stage` column.
  String get value {
    switch (this) {
      case BatchStage.rawBangles:
        return 'raw_bangles';
      case BatchStage.polish:
        return 'polish';
      case BatchStage.gold:
        return 'gold';
      case BatchStage.mena:
        return 'mena';
      case BatchStage.packaging:
        return 'packaging';
      case BatchStage.inventory:
        return 'inventory';
    }
  }

  /// Human-readable label for UI display.
  String get label {
    switch (this) {
      case BatchStage.rawBangles:
        return 'Raw Bangles';
      case BatchStage.polish:
        return 'Polish';
      case BatchStage.gold:
        return 'Gold';
      case BatchStage.mena:
        return 'Mena';
      case BatchStage.packaging:
        return 'Packaging';
      case BatchStage.inventory:
        return 'Inventory';
    }
  }

  /// Parse a DB string. Returns null if unrecognised.
  static BatchStage? fromString(String? value) {
    if (value == null) return null;
    for (final stage in BatchStage.values) {
      if (stage.value == value) return stage;
    }
    return null;
  }
}

// ─────────────────────────────────────────────────────────────────────────────

/// Status of a stage transaction row.
enum TransactionStatus {
  active,
  completed,
  cancelled;

  String get value => name; // 'active' | 'completed' | 'cancelled'

  static TransactionStatus fromString(String value) {
    switch (value) {
      case 'completed':
        return TransactionStatus.completed;
      case 'cancelled':
        return TransactionStatus.cancelled;
      default:
        return TransactionStatus.active;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────

/// Whether the stage_transaction row represents giving or receiving work.
enum TransactionType {
  give,
  receive;

  String get value => name; // 'give' | 'receive'

  static TransactionType fromString(String value) {
    return value == 'receive' ? TransactionType.receive : TransactionType.give;
  }
}

// ─────────────────────────────────────────────────────────────────────────────

/// Payment status used on invoices.
enum PaymentStatus {
  pending,
  partial,
  paid;

  String get value => name;

  static PaymentStatus fromString(String? value) {
    switch (value) {
      case 'partial':
        return PaymentStatus.partial;
      case 'paid':
        return PaymentStatus.paid;
      default:
        return PaymentStatus.pending;
    }
  }
}
