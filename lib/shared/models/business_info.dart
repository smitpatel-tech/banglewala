/// Business information used in PDF headers across all karigar hisab statements
/// and GST invoices.
class BusinessInfo {
  // ── Core ─────────────────────────────────────────────────────────────────────
  /// Display name of the business (used as heading in PDFs).
  /// Also accessible via the legacy `name` getter.
  final String businessName;

  /// GSTIN if the business is GST registered
  final String? gstin;

  /// Phone number
  final String? phone;

  /// URL of the business logo (for PDF headers)
  final String? logoUrl;

  // ── Address ───────────────────────────────────────────────────────────────────
  final String? address;
  final String? city;
  final String? state;
  final String? pincode;

  // ── Bank details (for invoice PDF) ───────────────────────────────────────────
  final String? bankName;
  final String? bankBranch;
  final String? accountNumber;
  final String? ifscCode;

  const BusinessInfo({
    // Accept both `name` and `businessName` for backward compatibility.
    // When `name` is passed, it fills `businessName`.
    String? name,
    String? businessName,
    this.gstin,
    this.phone,
    this.logoUrl,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.bankName,
    this.bankBranch,
    this.accountNumber,
    this.ifscCode,
  }) : businessName = businessName ?? name ?? 'My Business';

  /// Legacy accessor — returns [businessName] for code that still uses `.name`
  String get name => businessName;

  /// Convenience: builds a single address line for PDF headers.
  String get displayAddress {
    final parts = [
      if (address?.isNotEmpty == true) address!,
      if (city?.isNotEmpty == true) city!,
      if (state?.isNotEmpty == true) state!,
      if (pincode?.isNotEmpty == true) pincode!,
    ];
    return parts.join(', ');
  }

  /// Builds a [BusinessInfo] from a `business_settings` Supabase row.
  factory BusinessInfo.fromJson(Map<String, dynamic> json) {
    return BusinessInfo(
      businessName:  json['business_name'] as String? ?? 'My Business',
      gstin:         json['gstin'] as String?,
      phone:         json['phone'] as String?,
      logoUrl:       json['logo_url'] as String?,
      address:       json['address'] as String?,
      city:          json['city'] as String?,
      state:         json['state'] as String?,
      pincode:       json['pincode'] as String?,
      bankName:      json['bank_name'] as String?,
      bankBranch:    json['bank_branch'] as String?,
      accountNumber: json['account_number'] as String?,
      ifscCode:      json['ifsc_code'] as String?,
    );
  }
}
