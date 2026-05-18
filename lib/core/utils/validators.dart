/// Common form validators used across the app.
class Validators {
  Validators._();

  static String? required(String? value, {String? fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName is required' : 'Required';
    }
    return null;
  }

  static String? karigarName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Name is required';
    }
    if (value.trim().length > 50) {
      return 'Name cannot exceed 50 characters';
    }
    // Allow English letters, Gujarati letters (\u0A80-\u0AFF), and spaces
    final nameRegex = RegExp(r'^[a-zA-Z\u0A80-\u0AFF\s]+$');
    if (!nameRegex.hasMatch(value.trim())) {
      return 'Only English/Gujarati letters and spaces allowed';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required';
    final emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  static String? positiveNumber(String? value, {String? fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName is required' : 'Required';
    }
    final num = double.tryParse(value.trim());
    if (num == null) return 'Enter a valid number';
    if (num <= 0) return 'Must be greater than 0';
    return null;
  }

  static String? nonNegativeNumber(String? value, {String? fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName is required' : 'Required';
    }
    final num = double.tryParse(value.trim());
    if (num == null) return 'Enter a valid number';
    if (num < 0) return 'Cannot be negative';
    return null;
  }

  static String? positiveInt(String? value, {String? fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return fieldName != null ? '$fieldName is required' : 'Required';
    }
    final n = int.tryParse(value.trim());
    if (n == null) return 'Enter a whole number';
    if (n <= 0) return 'Must be greater than 0';
    return null;
  }

  /// GST format: 2 digits + 10 alphanum + 1 digit + 1 alpha + 1 digit/alpha
  static String? gstin(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final gstRegex =
        RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$');
    if (!gstRegex.hasMatch(value.trim().toUpperCase())) {
      return 'Enter a valid GSTIN (e.g. 24AABCU9603R1ZX)';
    }
    return null;
  }

  static String? phone(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final phoneRegex = RegExp(r'^[6-9]\d{9}$');
    if (!phoneRegex.hasMatch(value.trim())) {
      return 'Enter a valid 10-digit mobile number';
    }
    return null;
  }

  static String? pincode(String? value) {
    if (value == null || value.trim().isEmpty) return null; // Optional
    final pincodeRegex = RegExp(r'^\d{6}$');
    if (!pincodeRegex.hasMatch(value.trim())) {
      return 'Enter a valid 6-digit pincode';
    }
    return null;
  }

  /// Validates design number uniqueness hint — format validation only.
  static String? designNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Design number is required';
    }
    if (value.trim().length > 20) return 'Max 20 characters allowed';
    return null;
  }

  static String? combine(String? v, List<String? Function(String?)> fns) {
    for (final fn in fns) {
      final err = fn(v);
      if (err != null) return err;
    }
    return null;
  }
}
