import 'invoice_item_model.dart';
import 'payment_model.dart';

// ── Enums ────────────────────────────────────────────────────────────────────

enum PaymentStatus {
  pending,
  partial,
  paid;

  static PaymentStatus fromString(String s) {
    return PaymentStatus.values.firstWhere(
      (e) => e.name == s,
      orElse: () => PaymentStatus.pending,
    );
  }

  String get label {
    switch (this) {
      case PaymentStatus.pending: return 'Pending';
      case PaymentStatus.partial: return 'Partial';
      case PaymentStatus.paid:    return 'Paid';
    }
  }
}

enum InvoiceStatus {
  active,
  draft,
  cancelled;

  static InvoiceStatus fromString(String s) {
    return InvoiceStatus.values.firstWhere(
      (e) => e.name == s,
      orElse: () => InvoiceStatus.active,
    );
  }
}

// ── InvoiceModel ─────────────────────────────────────────────────────────────

class InvoiceModel {
  final String id;
  final String invoiceNumber;
  final String customerId;
  final String? customerName;         // joined
  final String? customerGstin;        // joined
  final String? customerState;        // joined
  final String? customerAddress;      // joined (full display address)
  final DateTime date;
  final double subtotal;       // sum of item taxable amounts
  final double discount;       // flat discount applied before GST
  final double cgstAmount;
  final double sgstAmount;
  final double igstAmount;
  final double total;
  final double amountPaid;
  final double balanceDue;            // generated column from DB
  final PaymentStatus paymentStatus;
  final bool isInterstate;
  final String? notes;
  final InvoiceStatus status;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // Nested — populated on detail fetch
  final List<InvoiceItemModel> items;
  final List<PaymentModel> payments;

  const InvoiceModel({
    required this.id,
    required this.invoiceNumber,
    required this.customerId,
    this.customerName,
    this.customerGstin,
    this.customerState,
    this.customerAddress,
    required this.date,
    required this.subtotal,
    this.discount = 0,
    required this.cgstAmount,
    required this.sgstAmount,
    required this.igstAmount,
    required this.total,
    this.amountPaid = 0,
    this.balanceDue = 0,
    this.paymentStatus = PaymentStatus.pending,
    this.isInterstate = false,
    this.notes,
    this.status = InvoiceStatus.active,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.items = const [],
    this.payments = const [],
  });

  factory InvoiceModel.fromJson(Map<String, dynamic> json) {
    // Handle joined customer fields (from .select('*, customers(...)'))
    final customer = json['customers'] as Map<String, dynamic>?;

    // Build nested items if present
    List<InvoiceItemModel> items = [];
    if (json['invoice_items'] is List) {
      items = (json['invoice_items'] as List)
          .map((e) => InvoiceItemModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    // Build nested payments if present
    List<PaymentModel> payments = [];
    if (json['payments'] is List) {
      payments = (json['payments'] as List)
          .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    return InvoiceModel(
      id:              json['id'] as String,
      invoiceNumber:   json['invoice_number'] as String,
      customerId:      json['customer_id'] as String,
      customerName:    customer?['business_name'] as String?,
      customerGstin:   customer?['gstin'] as String?,
      customerState:   customer?['state'] as String?,
      customerAddress: _buildAddress(customer),
      date:            DateTime.parse(json['date'] as String),
      subtotal:        _toDouble(json['subtotal']),
      discount:        _toDouble(json['discount']),
      cgstAmount:      _toDouble(json['cgst_amount']),
      sgstAmount:      _toDouble(json['sgst_amount']),
      igstAmount:      _toDouble(json['igst_amount']),
      total:           _toDouble(json['total']),
      amountPaid:      _toDouble(json['amount_paid']),
      balanceDue:      _toDouble(json['total']) - _toDouble(json['amount_paid']),
      paymentStatus:   PaymentStatus.fromString(
                         json['payment_status'] as String? ?? 'pending'),
      isInterstate:    json['is_intrastate'] as bool? ?? // DB col: is_intrastate
                       json['is_interstate'] as bool? ?? false,
      notes:           json['notes'] as String?,
      status:          InvoiceStatus.fromString(
                         json['status'] as String? ?? 'active'),
      createdBy:       json['created_by'] as String?,
      createdAt:       json['created_at'] != null
                         ? DateTime.tryParse(json['created_at'] as String)
                         : null,
      updatedAt:       json['updated_at'] != null
                         ? DateTime.tryParse(json['updated_at'] as String)
                         : null,
      items:           items,
      payments:        payments,
    );
  }

  static double _toDouble(dynamic v) {
    if (v == null) return 0.0;
    return double.tryParse(v.toString()) ?? 0.0;
  }

  static String? _buildAddress(Map<String, dynamic>? c) {
    if (c == null) return null;
    final parts = <String>[
      if ((c['address_line1'] as String?)?.isNotEmpty == true) c['address_line1'] as String,
      if ((c['city'] as String?)?.isNotEmpty == true) c['city'] as String,
      if ((c['state'] as String?)?.isNotEmpty == true) c['state'] as String,
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  Map<String, dynamic> toJson() => {
    'invoice_number': invoiceNumber,
    'customer_id':    customerId,
    'date':           date.toIso8601String().substring(0, 10),
    'subtotal':       subtotal,
    'discount':       discount,
    'cgst_amount':    cgstAmount,
    'sgst_amount':    sgstAmount,
    'igst_amount':    igstAmount,
    'total':          total,
    'amount_paid':    amountPaid,
    'payment_status': paymentStatus.name,
    'is_intrastate':  isInterstate,  // DB column name
    'notes':          notes,
    'status':         status.name,
  };

  InvoiceModel copyWith({
    double? amountPaid,
    double? balanceDue,
    PaymentStatus? paymentStatus,
    List<PaymentModel>? payments,
    List<InvoiceItemModel>? items,
  }) {
    return InvoiceModel(
      id:              id,
      invoiceNumber:   invoiceNumber,
      customerId:      customerId,
      customerName:    customerName,
      customerGstin:   customerGstin,
      customerState:   customerState,
      customerAddress: customerAddress,
      date:            date,
      subtotal:        subtotal,
      discount:        discount,
      cgstAmount:      cgstAmount,
      sgstAmount:      sgstAmount,
      igstAmount:      igstAmount,
      total:           total,
      amountPaid:      amountPaid ?? this.amountPaid,
      balanceDue:      balanceDue ?? this.balanceDue,
      paymentStatus:   paymentStatus ?? this.paymentStatus,
      isInterstate:    isInterstate,
      notes:           notes,
      status:          status,
      createdBy:       createdBy,
      createdAt:       createdAt,
      updatedAt:       updatedAt,
      items:           items ?? this.items,
      payments:        payments ?? this.payments,
    );
  }
}
