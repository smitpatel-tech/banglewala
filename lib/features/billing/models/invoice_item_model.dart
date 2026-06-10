// ── InvoiceItemModel ─────────────────────────────────────────────────────────

class InvoiceItemModel {
  final String? id;           // null for unsaved (UI draft items)
  final String? invoiceId;
  final String? designId;
  final String description;
  final String hsnCode;
  final String? size;         // '2/2', '2/4', '2/6', '2/8', '2/10'
  final String unit;          // 'Pairs', 'Dozen', 'Box', 'Kg', 'Custom'
  final double quantity;
  final double rate;
  final double taxableAmount;
  final double gstRate;       // 3.0 for bangles
  final double gstAmount;
  final double total;
  final int sortOrder;

  // For display only (joined from designs table in some queries)
  final String? designName;
  final String? designNumber;
  final String? designPhotoUrl;

  const InvoiceItemModel({
    this.id,
    this.invoiceId,
    this.designId,
    required this.description,
    this.hsnCode = '7117',
    this.size,
    this.unit = 'Pairs',
    required this.quantity,
    required this.rate,
    required this.taxableAmount,
    this.gstRate = 3.0,
    required this.gstAmount,
    required this.total,
    this.sortOrder = 0,
    this.designName,
    this.designNumber,
    this.designPhotoUrl,
  });

  factory InvoiceItemModel.fromJson(Map<String, dynamic> json) {
    final design = json['designs'] as Map<String, dynamic>?;
    return InvoiceItemModel(
      id:             json['id'] as String?,
      invoiceId:      json['invoice_id'] as String?,
      designId:       json['design_id'] as String?,
      description:    json['description'] as String,
      hsnCode:        json['hsn_code'] as String? ?? '7117',
      size:           json['size'] as String?,
      unit:           json['unit'] as String? ?? 'Pairs',
      quantity:       double.tryParse(json['quantity'].toString()) ?? 0,
      rate:           double.tryParse(json['rate'].toString()) ?? 0,
      taxableAmount:  double.tryParse(json['taxable_amount'].toString()) ?? 0,
      gstRate:        double.tryParse(json['gst_rate'].toString()) ?? 3.0,
      gstAmount:      double.tryParse(json['gst_amount'].toString()) ?? 0,
      // DB has total_amount; we also added a 'total' column as alias
      total:          double.tryParse((json['total'] ?? json['total_amount'])?.toString() ?? '0') ?? 0,
      sortOrder:      json['sort_order'] as int? ?? 0,
      designName:     design?['name_en'] as String?,
      designNumber:   design?['design_number'] as String?,
      designPhotoUrl: design?['photo_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'invoice_id':     invoiceId,
    'design_id':      designId,
    'description':    description,
    'hsn_code':       hsnCode,
    'size':           size,
    'unit':           unit,
    'quantity':       quantity,
    'rate':           rate,
    'taxable_amount': taxableAmount,
    'gst_rate':       gstRate,
    'gst_amount':     gstAmount,
    'total':          total,       // added column
    'total_amount':   total,       // original DB column
    'sort_order':     sortOrder,
  };

  /// Factory for building a draft item from user input (before save)
  factory InvoiceItemModel.draft({
    String? designId,
    String? designName,
    String? designNumber,
    String? designPhotoUrl,
    String description = '',
    String hsnCode = '7117',
    String? size,
    String unit = 'Pairs',
    double quantity = 1,
    double rate = 0,
    int sortOrder = 0,
  }) {
    final taxable = quantity * rate;
    const gstRate = 3.0;
    final gst = taxable * gstRate / 100;
    return InvoiceItemModel(
      designId:       designId,
      designName:     designName,
      designNumber:   designNumber,
      designPhotoUrl: designPhotoUrl,
      description:    description,
      hsnCode:        hsnCode,
      size:           size,
      unit:           unit,
      quantity:       quantity,
      rate:           rate,
      taxableAmount:  taxable,
      gstRate:        gstRate,
      gstAmount:      gst,
      total:          taxable + gst,
      sortOrder:      sortOrder,
    );
  }

  /// Returns a recalculated copy after qty/rate change
  InvoiceItemModel recalculate({double? quantity, double? rate}) {
    final q = quantity ?? this.quantity;
    final r = rate ?? this.rate;
    final taxable = q * r;
    final gst = taxable * gstRate / 100;
    return InvoiceItemModel(
      id:             id,
      invoiceId:      invoiceId,
      designId:       designId,
      designName:     designName,
      designNumber:   designNumber,
      designPhotoUrl: designPhotoUrl,
      description:    description,
      hsnCode:        hsnCode,
      size:           size,
      unit:           unit,
      quantity:       q,
      rate:           r,
      taxableAmount:  taxable,
      gstRate:        gstRate,
      gstAmount:      gst,
      total:          taxable + gst,
      sortOrder:      sortOrder,
    );
  }

  InvoiceItemModel copyWith({
    String? designId,
    String? designName,
    String? designNumber,
    String? designPhotoUrl,
    String? description,
    String? hsnCode,
    String? size,
    String? unit,
    double? quantity,
    double? rate,
    int? sortOrder,
  }) {
    final q = quantity ?? this.quantity;
    final r = rate ?? this.rate;
    final taxable = q * r;
    final gst = taxable * gstRate / 100;
    return InvoiceItemModel(
      id:             id,
      invoiceId:      invoiceId,
      designId:       designId ?? this.designId,
      designName:     designName ?? this.designName,
      designNumber:   designNumber ?? this.designNumber,
      designPhotoUrl: designPhotoUrl ?? this.designPhotoUrl,
      description:    description ?? this.description,
      hsnCode:        hsnCode ?? this.hsnCode,
      size:           size ?? this.size,
      unit:           unit ?? this.unit,
      quantity:       q,
      rate:           r,
      taxableAmount:  taxable,
      gstRate:        gstRate,
      gstAmount:      gst,
      total:          taxable + gst,
      sortOrder:      sortOrder ?? this.sortOrder,
    );
  }
}
