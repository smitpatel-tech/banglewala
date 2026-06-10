// ── GSTIN Validator ───────────────────────────────────────────────────────────
//
// GSTIN format: 2 digit state code + 10 char PAN + 1 entity number + Z + 1 check
// Example: 24AAGGR5055K1Z5
// ─────────────────────────────────────────────────────────────────────────────

class GstinValidator {
  GstinValidator._();

  // Regex matching standard 15-char GSTIN
  static final RegExp _gstinRegex = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$',
  );

  /// Returns null if valid, or an error message string if invalid.
  static String? validate(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'GSTIN is required';
    }
    final cleaned = value.trim().toUpperCase();
    if (cleaned.length != 15) {
      return 'GSTIN must be exactly 15 characters';
    }
    if (!_gstinRegex.hasMatch(cleaned)) {
      return 'Invalid GSTIN format (e.g. 24AAGGR5055K1Z5)';
    }
    return null; // valid
  }

  /// Extracts the 2-digit state code from a GSTIN.
  /// Returns null if GSTIN is invalid.
  static String? stateCode(String? gstin) {
    if (gstin == null || gstin.length < 2) return null;
    return gstin.substring(0, 2);
  }

  /// Maps a 2-digit state code to the state name.
  static String? stateFromCode(String code) {
    return _stateCodes[code];
  }

  /// Maps a state name to its 2-digit code.
  static String? codeFromState(String state) {
    final lower = state.toLowerCase().trim();
    for (final entry in _stateCodes.entries) {
      if (entry.value.toLowerCase() == lower) return entry.key;
    }
    return null;
  }

  static const Map<String, String> _stateCodes = {
    '01': 'Jammu & Kashmir',
    '02': 'Himachal Pradesh',
    '03': 'Punjab',
    '04': 'Chandigarh',
    '05': 'Uttarakhand',
    '06': 'Haryana',
    '07': 'Delhi',
    '08': 'Rajasthan',
    '09': 'Uttar Pradesh',
    '10': 'Bihar',
    '11': 'Sikkim',
    '12': 'Arunachal Pradesh',
    '13': 'Nagaland',
    '14': 'Manipur',
    '15': 'Mizoram',
    '16': 'Tripura',
    '17': 'Meghalaya',
    '18': 'Assam',
    '19': 'West Bengal',
    '20': 'Jharkhand',
    '21': 'Odisha',
    '22': 'Chhattisgarh',
    '23': 'Madhya Pradesh',
    '24': 'Gujarat',
    '26': 'Dadra & Nagar Haveli and Daman & Diu',
    '27': 'Maharashtra',
    '28': 'Andhra Pradesh',
    '29': 'Karnataka',
    '30': 'Goa',
    '31': 'Lakshadweep',
    '32': 'Kerala',
    '33': 'Tamil Nadu',
    '34': 'Puducherry',
    '35': 'Andaman & Nicobar Islands',
    '36': 'Telangana',
    '37': 'Andhra Pradesh (New)',
    '38': 'Ladakh',
  };

  /// All Indian states list for dropdowns
  static List<String> get allStates => _stateCodes.values.toList()..sort();
}
