import 'package:flutter/material.dart';

// ── Enums ────────────────────────────────────────────────────────────────────

enum PaymentMode {
  cash,
  upi,
  bank,
  cheque,
  other;

  static PaymentMode fromString(String s) {
    return PaymentMode.values.firstWhere(
      (e) => e.name == s,
      orElse: () => PaymentMode.cash,
    );
  }

  String get label {
    switch (this) {
      case PaymentMode.cash:   return 'Cash';
      case PaymentMode.upi:    return 'UPI';
      case PaymentMode.bank:   return 'Bank Transfer';
      case PaymentMode.cheque: return 'Cheque';
      case PaymentMode.other:  return 'Other';
    }
  }

  IconData get icon {
    switch (this) {
      case PaymentMode.cash:   return Icons.payments_outlined;
      case PaymentMode.upi:    return Icons.qr_code_scanner;
      case PaymentMode.bank:   return Icons.account_balance;
      case PaymentMode.cheque: return Icons.receipt_long;
      case PaymentMode.other:  return Icons.credit_card;
    }
  }
}

// ── PaymentModel ─────────────────────────────────────────────────────────────

class PaymentModel {
  final String? id;           // null for unsaved
  final String invoiceId;
  final double amount;
  final DateTime date;
  final PaymentMode paymentMode;
  final String? reference;
  final String? notes;
  final String? createdBy;
  final DateTime? createdAt;

  // Joined fields (for payment history list)
  final String? invoiceNumber;
  final String? customerName;

  const PaymentModel({
    this.id,
    required this.invoiceId,
    required this.amount,
    required this.date,
    required this.paymentMode,
    this.reference,
    this.notes,
    this.createdBy,
    this.createdAt,
    this.invoiceNumber,
    this.customerName,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    final invoice = json['invoices'] as Map<String, dynamic>?;
    final customer = invoice?['customers'] as Map<String, dynamic>?;

    return PaymentModel(
      id:            json['id'] as String?,
      invoiceId:     json['invoice_id'] as String,
      amount:        double.tryParse(json['amount'].toString()) ?? 0,
      date:          DateTime.parse(json['date'] as String),
      // DB originally has 'mode', we added 'payment_mode' as alias
      paymentMode:   PaymentMode.fromString(
                       (json['payment_mode'] as String?) ??
                       (json['mode'] as String?) ?? 'cash'),
      reference:     json['reference'] as String?,
      notes:         json['notes'] as String?,
      createdBy:     json['created_by'] as String?,
      createdAt:     json['created_at'] != null
                       ? DateTime.tryParse(json['created_at'] as String)
                       : null,
      invoiceNumber: invoice?['invoice_number'] as String?,
      customerName:  customer?['business_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'invoice_id':    invoiceId,
    'amount':        amount,
    'date':          date.toIso8601String().substring(0, 10),
    'mode':          paymentMode.name,         // original DB column
    'payment_mode':  paymentMode.name,         // added column
    'reference':     reference,
    'notes':         notes,
  };
}
