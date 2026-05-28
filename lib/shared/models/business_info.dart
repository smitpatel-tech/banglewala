/// Business information used in PDF headers across all karigar hisab statements.
class BusinessInfo {
  final String name;
  final String? address;
  final String? phone;
  final String? gstin;
  final String? logoUrl;

  const BusinessInfo({
    required this.name,
    this.address,
    this.phone,
    this.gstin,
    this.logoUrl,
  });
}
