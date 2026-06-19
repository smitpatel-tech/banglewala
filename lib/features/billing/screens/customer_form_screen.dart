import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../models/customer_model.dart';
import '../../../core/utils/error_formatter.dart';
import '../utils/gstin_validator.dart';

// The customers provider is defined inside the repository file
import '../repositories/customers_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Indian state options for dropdown
// ─────────────────────────────────────────────────────────────────────────────
const List<String> _kIndianStates = [
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chandigarh',
  'Chhattisgarh',
  'Dadra & Nagar Haveli and Daman & Diu',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Ladakh',
  'Lakshadweep',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Puducherry',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class CustomerFormScreen extends ConsumerStatefulWidget {
  final CustomerModel? customer; // null = Add mode

  const CustomerFormScreen({super.key, this.customer});

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen> {
  // Form key
  final _formKey = GlobalKey<FormState>();

  // Section 1 controllers
  final _businessNameCtrl = TextEditingController();
  final _contactPersonCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  bool _isGstRegistered = false;

  // Section 2 controllers (GST)
  final _gstinCtrl = TextEditingController();
  final _stateCodeCtrl = TextEditingController();
  String _gstState = 'Gujarat';

  // Section 3 controllers (Address)
  final _address1Ctrl = TextEditingController();
  final _address2Ctrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  String _addressState = 'Gujarat';
  final _pincodeCtrl = TextEditingController();

  // Section 4 (Notes)
  final _notesCtrl = TextEditingController();

  // Submission state
  bool _isSubmitting = false;

  // ── Real-time validation state ────────────────────────────────────────────
  // Track which fields have been interacted with and their current error state.
  // Errors are shown inline as soon as the user modifies a field (not just on submit).
  String? _phoneError;
  String? _emailError;
  String? _gstinError;
  String? _businessNameError;
  String? _address1Error;
  String? _cityError;

  bool get _isEditMode => widget.customer != null;

  // ── Sanitise a plain text string (strip control chars, collapse whitespace) ──
  String _sanitize(String raw) {
    // Remove non-printable characters (keep regular unicode letters/digits/punctuation)
    final stripped = raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '');
    return stripped;
  }

  String _sanitizeAlpha(String raw) {
    // Allow only letters, digits, spaces, and common punctuation for names
    return _sanitize(raw).replaceAll(RegExp(r'''[<>"'\\]'''), '');
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------
  @override
  void initState() {
    super.initState();
    _populateFromCustomer();
  }

  void _populateFromCustomer() {
    final c = widget.customer;
    if (c == null) return;

    _businessNameCtrl.text = c.businessName;
    _contactPersonCtrl.text = c.contactPerson ?? '';
    _phoneCtrl.text = c.phone ?? '';
    _emailCtrl.text = c.email ?? '';
    _isGstRegistered = c.isGstRegistered;
    _gstinCtrl.text = c.gstin ?? '';
    _stateCodeCtrl.text = c.stateCode;
    _gstState = _normalizeState(c.state);
    _address1Ctrl.text = c.addressLine1 ?? '';
    _address2Ctrl.text = c.addressLine2 ?? '';
    _cityCtrl.text = c.city ?? '';
    _addressState = _normalizeState(c.state);
    _pincodeCtrl.text = c.pincode ?? '';
    _notesCtrl.text = c.notes ?? '';
  }

  String _normalizeState(String state) {
    return _kIndianStates.contains(state) ? state : 'Gujarat';
  }

  @override
  void dispose() {
    _businessNameCtrl.dispose();
    _contactPersonCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _gstinCtrl.dispose();
    _stateCodeCtrl.dispose();
    _address1Ctrl.dispose();
    _address2Ctrl.dispose();
    _cityCtrl.dispose();
    _pincodeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Real-time field validators (called on every onChange)
  // ---------------------------------------------------------------------------
  void _onBusinessNameChanged(String value) {
    setState(() {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        _businessNameError = 'Business name is required';
      } else if (trimmed.length < 3) {
        _businessNameError = 'Minimum 3 characters required';
      } else {
        _businessNameError = null;
      }
    });
  }

  void _onPhoneChanged(String value) {
    setState(() {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        _phoneError = null; // optional field
      } else if (!RegExp(r'^\d{10}$').hasMatch(trimmed)) {
        if (trimmed.length > 10) {
          _phoneError = 'Phone must be exactly 10 digits';
        } else if (!RegExp(r'^\d+$').hasMatch(trimmed)) {
          _phoneError = 'Phone must contain only digits';
        } else {
          _phoneError = 'Phone must be exactly 10 digits (${trimmed.length}/10)';
        }
      } else {
        _phoneError = null;
      }
    });
  }

  void _onEmailChanged(String value) {
    setState(() {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        _emailError = null; // optional
      } else if (!trimmed.contains('@')) {
        _emailError = 'Email must contain @';
      } else if (!RegExp(r'^[\w.+\-]+@[\w\-]+\.[a-zA-Z]{2,}$').hasMatch(trimmed)) {
        _emailError = 'Enter a valid email (e.g. user@example.com)';
      } else {
        _emailError = null;
      }
    });
  }

  void _onGstinChanged(String value) {
    final upper = value.toUpperCase();
    // Auto-fill state from GSTIN prefix
    final code = GstinValidator.stateCode(upper);
    if (code != null && code.length == 2) {
      final stateName = GstinValidator.stateFromCode(code);
      setState(() {
        _stateCodeCtrl.text = code;
        if (stateName != null) {
          _gstState = _normalizeState(stateName);
          _addressState = _normalizeState(stateName);
        }
      });
    }
    // Real-time GSTIN error
    setState(() {
      if (_isGstRegistered && upper.isNotEmpty) {
        _gstinError = GstinValidator.validate(upper);
      } else {
        _gstinError = null;
      }
    });
  }

  void _onAddress1Changed(String value) {
    setState(() {
      _address1Error = value.trim().isEmpty ? 'Address line 1 is required' : null;
    });
  }

  void _onCityChanged(String value) {
    setState(() {
      _cityError = value.trim().isEmpty ? 'City is required' : null;
    });
  }

  // ---------------------------------------------------------------------------
  // Save / update
  // ---------------------------------------------------------------------------
  Future<void> _submit() async {
    // Trigger all validators
    final formValid = _formKey.currentState!.validate();
    if (!formValid) return;

    // Also check real-time errors
    if (_phoneError != null || _emailError != null || _gstinError != null) return;

    setState(() => _isSubmitting = true);

    try {
      final data = <String, dynamic>{
        'business_name': _sanitizeAlpha(_businessNameCtrl.text.trim()),
        'contact_person': _contactPersonCtrl.text.trim().isEmpty
            ? null
            : _sanitizeAlpha(_contactPersonCtrl.text.trim()),
        'phone': _phoneCtrl.text.trim().isEmpty
            ? null
            : _phoneCtrl.text.trim(),
        'email': _emailCtrl.text.trim().isEmpty
            ? null
            : _emailCtrl.text.trim().toLowerCase(),
        'is_gst_registered': _isGstRegistered,
        'gstin': _isGstRegistered && _gstinCtrl.text.trim().isNotEmpty
            ? _gstinCtrl.text.trim().toUpperCase()
            : null,
        'state': _gstState,
        'state_code': _stateCodeCtrl.text.trim().isEmpty
            ? GstinValidator.codeFromState(_gstState) ?? '24'
            : _stateCodeCtrl.text.trim(),
        'address_line1': _address1Ctrl.text.trim().isEmpty
            ? null
            : _sanitize(_address1Ctrl.text.trim()),
        'address_line2': _address2Ctrl.text.trim().isEmpty
            ? null
            : _sanitize(_address2Ctrl.text.trim()),
        'city': _cityCtrl.text.trim().isEmpty
            ? null
            : _sanitizeAlpha(_cityCtrl.text.trim()),
        'pincode': _pincodeCtrl.text.trim().isEmpty
            ? null
            : _pincodeCtrl.text.trim(),
        'notes': _notesCtrl.text.trim().isEmpty
            ? null
            : _sanitize(_notesCtrl.text.trim()),
      };

      if (_isEditMode) {
        await ref
            .read(customersProvider.notifier)
            .updateCustomer(widget.customer!.id, data);
      } else {
        await ref.read(customersProvider.notifier).addCustomer(data);
      }

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isEditMode
                ? 'Customer updated successfully'
                : 'Customer saved successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(formatNetworkError(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _deleteCustomer() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Customer?',
      message:
          'This will permanently delete the customer and all associated data.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isSubmitting = true);
    try {
      await ref
          .read(customersProvider.notifier)
          .deleteCustomer(widget.customer!.id);
      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Customer deleted successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete: ${formatNetworkError(e)}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Shared form field decoration
  // ---------------------------------------------------------------------------
  InputDecoration _fieldDecoration(
    String label, {
    String? hint,
    bool readOnly = false,
    String? errorText,
    bool showErrorIcon = false,
  }) {
    final hasError = errorText != null && errorText.isNotEmpty;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      errorText: errorText,
      // Allow multi-line error messages (GSTIN is long)
      errorMaxLines: 3,
      filled: true,
      fillColor: readOnly
          ? AppColors.surfaceVariant
          : hasError
              ? AppColors.error.withValues(alpha: 0.04)
              : AppColors.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      suffixIcon: showErrorIcon && hasError
          ? const Icon(Icons.error_outline, color: AppColors.error, size: 18)
          : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: hasError
            ? const BorderSide(color: AppColors.error, width: 1.5)
            : const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: hasError
            ? const BorderSide(color: AppColors.error, width: 2)
            : const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:
            const BorderSide(color: AppColors.error, width: 2),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Section card
  // ---------------------------------------------------------------------------
  Widget _sectionCard({
    required String title,
    required List<Widget> children,
    bool hasError = false,
  }) {
    return Card(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: hasError ? AppColors.error : AppColors.border,
          width: hasError ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(title, style: AppTextStyles.headlineSmall),
                if (hasError) ...[ 
                  const SizedBox(width: 8),
                  const Icon(Icons.error_outline,
                      color: AppColors.error, size: 16),
                ],
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _gap([double h = 12]) => SizedBox(height: h);

  // ---------------------------------------------------------------------------
  // Sections
  // ---------------------------------------------------------------------------
  Widget _buildBusinessInfoSection() {
    final sectionHasError = _businessNameError != null ||
        _phoneError != null ||
        _emailError != null;

    return _sectionCard(
      title: 'Business Information',
      hasError: sectionHasError,
      children: [
        // Business Name — real-time error
        TextFormField(
          controller: _businessNameCtrl,
          decoration: _fieldDecoration(
            'Business Name *',
            errorText: _businessNameError,
            showErrorIcon: true,
          ),
          textCapitalization: TextCapitalization.words,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'''[<>"'\\]''')),
          ],
          onChanged: _onBusinessNameChanged,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Business name is required';
            if (v.trim().length < 3) return 'Minimum 3 characters required';
            return null;
          },
        ),
        _gap(),

        // Contact Person
        TextFormField(
          controller: _contactPersonCtrl,
          decoration: _fieldDecoration('Contact Person', hint: 'Optional'),
          textCapitalization: TextCapitalization.words,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'''[<>"'\\]''')),
          ],
        ),
        _gap(),

        // Phone — max 10 digits, real-time error
        TextFormField(
          controller: _phoneCtrl,
          decoration: _fieldDecoration(
            'Phone',
            hint: '10-digit mobile number',
            errorText: _phoneError,
            showErrorIcon: true,
          ),
          keyboardType: TextInputType.phone,
          // Restrict input to digits only, max 10
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(10),
          ],
          onChanged: _onPhoneChanged,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return null;
            if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) {
              return 'Enter a valid 10-digit phone number';
            }
            return null;
          },
        ),
        _gap(),

        // Email — real-time @ validation
        TextFormField(
          controller: _emailCtrl,
          decoration: _fieldDecoration(
            'Email',
            hint: 'user@example.com',
            errorText: _emailError,
            showErrorIcon: true,
          ),
          keyboardType: TextInputType.emailAddress,
          // Only allow characters valid in email addresses
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'[\s]')),
          ],
          onChanged: _onEmailChanged,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return null;
            if (!v.trim().contains('@')) return 'Email must contain @';
            if (!RegExp(r'^[\w.+\-]+@[\w\-]+\.[a-zA-Z]{2,}$')
                .hasMatch(v.trim())) {
              return 'Enter a valid email (e.g. user@example.com)';
            }
            return null;
          },
        ),
        _gap(),

        // GST Registered Switch
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('GST Registered?', style: AppTextStyles.labelLarge),
                  Text('Toggle if customer has GSTIN',
                      style: AppTextStyles.caption),
                ],
              ),
            ),
            Switch(
              value: _isGstRegistered,
              onChanged: (v) => setState(() => _isGstRegistered = v),
              activeThumbColor: AppColors.primary,
              activeTrackColor: AppColors.primaryContainer,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildGstDetailsSection() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        child: child,
      ),
      child: _isGstRegistered
          ? Padding(
              key: const ValueKey('gst-section'),
              padding: EdgeInsets.zero,
              child: _sectionCard(
                title: 'GST Details',
                hasError: _gstinError != null,
                children: [
                  // GSTIN — real-time validation with full error display
                  TextFormField(
                    controller: _gstinCtrl,
                    decoration: _fieldDecoration(
                      'GSTIN *',
                      hint: 'e.g. 24AAGGR5055K1Z5',
                      errorText: _gstinError,
                      showErrorIcon: true,
                    ),
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 15,
                    buildCounter:
                        (_, {required currentLength, required isFocused, maxLength}) =>
                            Text(
                              '$currentLength / 15',
                              style: AppTextStyles.caption.copyWith(
                                color: currentLength == 15
                                    ? AppColors.success
                                    : AppColors.textSecondary,
                              ),
                            ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'[A-Za-z0-9]')),
                      LengthLimitingTextInputFormatter(15),
                      _UpperCaseTextFormatter(),
                    ],
                    onChanged: _onGstinChanged,
                    validator: (v) =>
                        _isGstRegistered ? GstinValidator.validate(v) : null,
                  ),
                  _gap(),

                  // State dropdown
                  DropdownButtonFormField<String>(
                    initialValue: _gstState,
                    decoration: _fieldDecoration('State *'),
                    isExpanded: true,
                    items: _kIndianStates
                        .map((s) =>
                            DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _gstState = v;
                        _addressState = v;
                        final code = GstinValidator.codeFromState(v);
                        if (code != null) _stateCodeCtrl.text = code;
                      });
                    },
                  ),
                  _gap(),

                  // State Code (read-only, auto-filled)
                  TextFormField(
                    controller: _stateCodeCtrl,
                    readOnly: true,
                    decoration: _fieldDecoration('State Code',
                        hint: 'Auto-filled', readOnly: true),
                  ),
                ],
              ),
            )
          : const SizedBox.shrink(key: ValueKey('gst-hidden')),
    );
  }

  Widget _buildAddressSection() {
    final sectionHasError =
        _address1Error != null || _cityError != null;

    return _sectionCard(
      title: 'Address',
      hasError: sectionHasError,
      children: [
        TextFormField(
          controller: _address1Ctrl,
          decoration: _fieldDecoration(
            'Address Line 1 *',
            errorText: _address1Error,
            showErrorIcon: true,
          ),
          textCapitalization: TextCapitalization.sentences,
          onChanged: _onAddress1Changed,
          validator: (v) {
            if (v == null || v.trim().isEmpty) {
              return 'Address line 1 is required';
            }
            return null;
          },
        ),
        _gap(),
        TextFormField(
          controller: _address2Ctrl,
          decoration: _fieldDecoration('Address Line 2', hint: 'Optional'),
          textCapitalization: TextCapitalization.sentences,
        ),
        _gap(),
        TextFormField(
          controller: _cityCtrl,
          decoration: _fieldDecoration(
            'City *',
            errorText: _cityError,
            showErrorIcon: true,
          ),
          textCapitalization: TextCapitalization.words,
          inputFormatters: [
            FilteringTextInputFormatter.deny(RegExp(r'''[0-9<>"'\\]''')),
          ],
          onChanged: _onCityChanged,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'City is required';
            return null;
          },
        ),
        _gap(),
        DropdownButtonFormField<String>(
          initialValue: _addressState,
          decoration: _fieldDecoration('State *'),
          isExpanded: true,
          items: _kIndianStates
              .map((s) => DropdownMenuItem(value: s, child: Text(s)))
              .toList(),
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              _addressState = v;
              if (!_isGstRegistered) {
                _gstState = v;
                final code = GstinValidator.codeFromState(v);
                if (code != null) _stateCodeCtrl.text = code;
              }
            });
          },
        ),
        _gap(),
        TextFormField(
          controller: _pincodeCtrl,
          decoration: _fieldDecoration('Pincode', hint: 'Optional'),
          keyboardType: TextInputType.number,
          maxLength: 6,
          buildCounter:
              (_, {required currentLength, required isFocused, maxLength}) =>
                  null,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          validator: (v) {
            if (v == null || v.trim().isEmpty) return null;
            if (!RegExp(r'^\d{6}$').hasMatch(v.trim())) {
              return 'Enter a valid 6-digit pincode';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildNotesSection() {
    return _sectionCard(
      title: 'Notes',
      children: [
        TextFormField(
          controller: _notesCtrl,
          decoration: _fieldDecoration('Notes',
              hint: 'Optional notes about this customer'),
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    // Count real-time errors to show summary hint before save
    final rtErrors = [
      _businessNameError,
      _phoneError,
      _emailError,
      _gstinError,
      _address1Error,
      _cityError,
    ].where((e) => e != null).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Error summary hint
        if (rtErrors > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.error, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$rtErrors field${rtErrors > 1 ? 's have' : ' has'} validation errors — scroll up to fix them',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),

        // Primary save button
        FilledButton(
          onPressed: _isSubmitting ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size.fromHeight(50),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
          ),
          child: _isSubmitting
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white),
                )
              : Text(
                  _isEditMode ? 'Update Customer' : 'Save Customer',
                  style: AppTextStyles.bodyMediumMedium
                      .copyWith(color: AppColors.textOnPrimary),
                ),
        ),
        if (_isEditMode) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: _isSubmitting ? null : _deleteCustomer,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Delete Customer'),
          ),
        ],
        const SizedBox(height: 10),
        TextButton(
          onPressed: _isSubmitting ? null : () => context.pop(),
          child: Text(
            'Cancel',
            style:
                AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Main build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _isEditMode ? 'Edit Customer' : 'Add Customer',
          style: AppTextStyles.headlineSmall,
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _buildBusinessInfoSection(),
            const SizedBox(height: 14),
            _buildGstDetailsSection(),
            if (_isGstRegistered) const SizedBox(height: 14),
            _buildAddressSection(),
            const SizedBox(height: 14),
            _buildNotesSection(),
            const SizedBox(height: 24),
            _buildActionButtons(),
          ],
        ),
      ),
    );
  }
}

// ── Helper: UpperCase text input formatter ─────────────────────────────────────
class _UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
