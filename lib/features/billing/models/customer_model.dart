// ── CustomerModel ────────────────────────────────────────────────────────────
// DB schema: customers table
// Key differences from initial plan:
//   - is_registered_gst (DB col) mapped to isGstRegistered
//   - address (DB col) + address_line1 (added col) both present
//   - address_line2 is an added column

class CustomerModel {
  final String id;
  final String businessName;
  final String? contactPerson;
  final String? phone;
  final String? email;
  final bool isGstRegistered;   // DB: is_registered_gst (+ is_gst_registered alias)
  final String? gstin;
  final String state;
  final String stateCode;
  final String? addressLine1;
  final String? addressLine2;
  final String? city;
  final String? pincode;
  final String? notes;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // Computed from invoices (populated optionally for list/report views)
  final double? outstandingBalance;
  final DateTime? lastInvoiceDate;

  const CustomerModel({
    required this.id,
    required this.businessName,
    this.contactPerson,
    this.phone,
    this.email,
    this.isGstRegistered = false,
    this.gstin,
    this.state = 'Gujarat',
    this.stateCode = '24',
    this.addressLine1,
    this.addressLine2,
    this.city,
    this.pincode,
    this.notes,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.outstandingBalance,
    this.lastInvoiceDate,
  });

  factory CustomerModel.fromJson(Map<String, dynamic> json) {
    return CustomerModel(
      id:                json['id'] as String,
      businessName:      json['business_name'] as String,
      contactPerson:     json['contact_person'] as String?,
      phone:             json['phone'] as String?,
      email:             json['email'] as String?,
      // DB has both is_registered_gst (original) and is_gst_registered (added)
      isGstRegistered:   (json['is_gst_registered'] as bool?) ??
                         (json['is_registered_gst'] as bool?) ?? false,
      gstin:             json['gstin'] as String?,
      state:             json['state'] as String? ?? 'Gujarat',
      stateCode:         json['state_code'] as String? ?? '24',
      // address_line1 is the added column; fall back to legacy 'address'
      addressLine1:      (json['address_line1'] as String?)?.isNotEmpty == true
                         ? json['address_line1'] as String
                         : json['address'] as String?,
      addressLine2:      json['address_line2'] as String?,
      city:              json['city'] as String?,
      pincode:           json['pincode'] as String?,
      notes:             json['notes'] as String?,
      createdBy:         json['created_by'] as String?,
      createdAt:         json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt:         json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'business_name':      businessName,
    'contact_person':     contactPerson,
    'phone':              phone,
    'email':              email,
    'is_gst_registered':  isGstRegistered,   // added column
    'is_registered_gst':  isGstRegistered,   // original column
    'gstin':              gstin,
    'state':              state,
    'state_code':         stateCode,
    'address':            addressLine1,       // original column
    'address_line1':      addressLine1,       // added column
    'address_line2':      addressLine2,
    'city':               city,
    'pincode':            pincode,
    'notes':              notes,
  };

  CustomerModel copyWith({
    String? businessName,
    String? contactPerson,
    String? phone,
    String? email,
    bool? isGstRegistered,
    String? gstin,
    String? state,
    String? stateCode,
    String? addressLine1,
    String? addressLine2,
    String? city,
    String? pincode,
    String? notes,
    double? outstandingBalance,
    DateTime? lastInvoiceDate,
  }) {
    return CustomerModel(
      id:                 id,
      businessName:       businessName ?? this.businessName,
      contactPerson:      contactPerson ?? this.contactPerson,
      phone:              phone ?? this.phone,
      email:              email ?? this.email,
      isGstRegistered:    isGstRegistered ?? this.isGstRegistered,
      gstin:              gstin ?? this.gstin,
      state:              state ?? this.state,
      stateCode:          stateCode ?? this.stateCode,
      addressLine1:       addressLine1 ?? this.addressLine1,
      addressLine2:       addressLine2 ?? this.addressLine2,
      city:               city ?? this.city,
      pincode:            pincode ?? this.pincode,
      notes:              notes ?? this.notes,
      createdBy:          createdBy,
      createdAt:          createdAt,
      updatedAt:          updatedAt,
      outstandingBalance: outstandingBalance ?? this.outstandingBalance,
      lastInvoiceDate:    lastInvoiceDate ?? this.lastInvoiceDate,
    );
  }

  /// Full display address as a single string
  String get displayAddress {
    final parts = <String>[
      if (addressLine1?.isNotEmpty == true) addressLine1!,
      if (addressLine2?.isNotEmpty == true) addressLine2!,
      if (city?.isNotEmpty == true) city!,
      if (state.isNotEmpty) state,
      if (pincode?.isNotEmpty == true) pincode!,
    ];
    return parts.join(', ');
  }

  /// True if customer is in Gujarat (intrastate)
  bool get isGujaratCustomer =>
      state.toLowerCase() == 'gujarat' || stateCode == '24';
}
