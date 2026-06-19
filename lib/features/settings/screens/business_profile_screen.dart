import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/business_settings_provider.dart';

class BusinessProfileScreen extends ConsumerStatefulWidget {
  const BusinessProfileScreen({super.key});

  @override
  ConsumerState<BusinessProfileScreen> createState() =>
      _BusinessProfileScreenState();
}

class _BusinessProfileScreenState
    extends ConsumerState<BusinessProfileScreen> {
  final _formKey  = GlobalKey<FormState>();
  bool _isEditing = false;
  bool _isSaving  = false;

  // Form controllers
  final _nameCtrl       = TextEditingController();
  final _bankBranchCtrl = TextEditingController();
  final _addressCtrl    = TextEditingController();
  final _cityCtrl       = TextEditingController();
  final _stateCtrl      = TextEditingController();
  final _pincodeCtrl    = TextEditingController();
  final _phoneCtrl      = TextEditingController();
  final _emailCtrl      = TextEditingController();
  final _gstinCtrl      = TextEditingController();
  final _bankNameCtrl   = TextEditingController();
  final _accountCtrl    = TextEditingController();
  final _ifscCtrl       = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bankBranchCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _stateCtrl.dispose();
    _pincodeCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _gstinCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountCtrl.dispose();
    _ifscCtrl.dispose();
    super.dispose();
  }

  void _populateControllers(BusinessSettings s) {
    _nameCtrl.text      = s.businessName;
    _bankBranchCtrl.text= s.bankBranch    ?? '';
    _addressCtrl.text   = s.address       ?? '';
    _cityCtrl.text      = s.city          ?? '';
    _stateCtrl.text     = s.state         ?? '';
    _pincodeCtrl.text   = s.pincode       ?? '';
    _phoneCtrl.text     = s.phone         ?? '';
    _emailCtrl.text     = s.email         ?? '';
    _gstinCtrl.text     = s.gstin         ?? '';
    _bankNameCtrl.text  = s.bankName      ?? '';
    _accountCtrl.text   = s.accountNumber ?? '';
    _ifscCtrl.text      = s.ifscCode      ?? '';
  }

  Future<void> _save(BusinessSettings current) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final updated = current.copyWith(
      businessName:  _nameCtrl.text.trim(),
      bankBranch:    _bankBranchCtrl.text.trim().isEmpty   ? null : _bankBranchCtrl.text.trim(),
      address:       _addressCtrl.text.trim().isEmpty  ? null : _addressCtrl.text.trim(),
      city:          _cityCtrl.text.trim().isEmpty      ? null : _cityCtrl.text.trim(),
      state:         _stateCtrl.text.trim().isEmpty     ? null : _stateCtrl.text.trim(),
      pincode:       _pincodeCtrl.text.trim().isEmpty   ? null : _pincodeCtrl.text.trim(),
      phone:         _phoneCtrl.text.trim().isEmpty     ? null : _phoneCtrl.text.trim(),
      email:         _emailCtrl.text.trim().isEmpty     ? null : _emailCtrl.text.trim(),
      gstin:         _gstinCtrl.text.trim().isEmpty     ? null : _gstinCtrl.text.trim().toUpperCase(),
      bankName:      _bankNameCtrl.text.trim().isEmpty  ? null : _bankNameCtrl.text.trim(),
      accountNumber: _accountCtrl.text.trim().isEmpty   ? null : _accountCtrl.text.trim(),
      ifscCode:      _ifscCtrl.text.trim().isEmpty      ? null : _ifscCtrl.text.trim().toUpperCase(),
    );

    final result =
        await ref.read(businessSettingsProvider.notifier).save(updated);
    if (!mounted) return;
    setState(() {
      _isSaving  = false;
      _isEditing = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(result is SaveSuccess
          ? '✓ Profile saved!'
          : formatNetworkError((result as SaveError).message)),
      backgroundColor:
          result is SaveSuccess ? AppColors.success : AppColors.error,
    ));
  }

  Future<void> _pickLogo() async {
    final url =
        await ref.read(businessSettingsProvider.notifier).pickAndUploadLogo();
    if (url != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('✓ Logo updated!'),
        backgroundColor: AppColors.success,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(businessSettingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor      = isDark ? const Color(0xFF121218) : const Color(0xFFF5F5F8);
    final surfaceColor = isDark ? const Color(0xFF1E1E26) : Colors.white;
    final borderColor  = isDark ? const Color(0xFF3A3A48) : AppColors.border;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: surfaceColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => context.pop(),
        ),
        title: const Text('Business Profile'),
        titleTextStyle: AppTextStyles.headlineSmall,
        actions: [
          settingsAsync.whenOrNull(
            data: (s) => _isEditing
                ? TextButton.icon(
                    onPressed: _isSaving ? null : () => _save(s),
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.check_rounded),
                    label: const Text('Save'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary),
                  )
                : TextButton.icon(
                    onPressed: () {
                      _populateControllers(s);
                      setState(() => _isEditing = true);
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary),
                  ),
          ) ?? const SizedBox.shrink(),
          if (_isEditing)
            IconButton(
              onPressed: () => setState(() => _isEditing = false),
              icon: const Icon(Icons.close),
              tooltip: 'Cancel',
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: borderColor),
        ),
      ),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(formatNetworkError(e))),
        data: (settings) {
          // Keep controllers updated when not actively editing
          if (!_isEditing) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_isEditing) {
                _populateControllers(settings);
              }
            });
          }
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ── Logo ──────────────────────────────────────────────────
              const SizedBox(height: 8),
              _LogoSection(
                logoUrl: settings.logoUrl,
                businessName: settings.businessName,
                onPickLogo: _pickLogo,
                isEditing: _isEditing,
              ),
              const SizedBox(height: 24),

              // ── Business Info ─────────────────────────────────────────
              _SectionCard(
                label: 'Business Info',
                color: surfaceColor,
                borderColor: borderColor,
                children: [
                  _field(
                    label: 'Business Name *',
                    controller: _nameCtrl,
                    icon: Icons.storefront_outlined,
                    hint: 'Enter business name',
                    readOnly: !_isEditing,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                  _field(
                    label: 'GSTIN',
                    controller: _gstinCtrl,
                    icon: Icons.receipt_long_outlined,
                    hint: 'GST number',
                    readOnly: !_isEditing,
                    textCapitalization: TextCapitalization.characters,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z]{1}[1-9A-Z]{1}Z[0-9A-Z]{1}$').hasMatch(v.trim().toUpperCase())) {
                        return 'Invalid GSTIN format';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Contact ───────────────────────────────────────────────
              _SectionCard(
                label: 'Contact',
                color: surfaceColor,
                borderColor: borderColor,
                children: [
                  _field(
                    label: 'Phone',
                    controller: _phoneCtrl,
                    icon: Icons.phone_outlined,
                    hint: 'Phone number',
                    readOnly: !_isEditing,
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^\d{10}$').hasMatch(v.trim())) {
                        return 'Must be exactly 10 digits';
                      }
                      return null;
                    },
                  ),
                  _field(
                    label: 'Email',
                    controller: _emailCtrl,
                    icon: Icons.email_outlined,
                    hint: 'Email address',
                    readOnly: !_isEditing,
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(v.trim())) {
                        return 'Invalid email address';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Address ───────────────────────────────────────────────
              _SectionCard(
                label: 'Address',
                color: surfaceColor,
                borderColor: borderColor,
                children: [
                  _field(
                    label: 'Street Address',
                    controller: _addressCtrl,
                    icon: Icons.location_on_outlined,
                    hint: 'Enter address',
                    readOnly: !_isEditing,
                    maxLines: 2,
                  ),
                  Row(children: [
                    Expanded(
                      child: _field(
                        label: 'City',
                        controller: _cityCtrl,
                        icon: Icons.location_city_outlined,
                        hint: 'City',
                        readOnly: !_isEditing,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field(
                        label: 'State',
                        controller: _stateCtrl,
                        icon: Icons.map_outlined,
                        hint: 'State',
                        readOnly: !_isEditing,
                      ),
                    ),
                  ]),
                  _field(
                    label: 'Pincode',
                    controller: _pincodeCtrl,
                    icon: Icons.pin_outlined,
                    hint: 'Pincode',
                    readOnly: !_isEditing,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^\d{6}$').hasMatch(v.trim())) {
                        return 'Must be exactly 6 digits';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // ── Bank Details ──────────────────────────────────────────
              _SectionCard(
                label: 'Bank Details',
                color: surfaceColor,
                borderColor: borderColor,
                children: [
                  _field(
                    label: 'Bank Name',
                    controller: _bankNameCtrl,
                    icon: Icons.account_balance_outlined,
                    hint: 'e.g. HDFC Bank',
                    readOnly: !_isEditing,
                  ),
                  _field(
                    label: 'Bank Branch',
                    controller: _bankBranchCtrl,
                    icon: Icons.account_balance_outlined,
                    hint: 'e.g. Main Branch',
                    readOnly: !_isEditing,
                  ),
                  _field(
                    label: 'Account Number',
                    controller: _accountCtrl,
                    icon: Icons.credit_card_outlined,
                    hint: 'Account number',
                    readOnly: !_isEditing,
                    keyboardType: TextInputType.number,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^\d+$').hasMatch(v.trim())) {
                        return 'Must contain only digits';
                      }
                      return null;
                    },
                  ),
                  _field(
                    label: 'IFSC Code',
                    controller: _ifscCtrl,
                    icon: Icons.tag_outlined,
                    hint: 'e.g. HDFC0001234',
                    readOnly: !_isEditing,
                    textCapitalization: TextCapitalization.characters,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      if (!RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(v.trim().toUpperCase())) {
                        return 'Invalid IFSC Code format';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 32),
            ],
          ),
        );
        },
      ),
    );
  }

  Widget _field({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required bool readOnly,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? Function(String?)? validator,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        maxLines: maxLines,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, size: 20),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          filled: readOnly,
          fillColor: readOnly
              ? (isDark ? const Color(0xFF2A2A35) : const Color(0xFFF0F0F5))
              : null,
        ),
      ),
    );
  }
}

// ── Logo Section ──────────────────────────────────────────────────────────────

class _LogoSection extends StatelessWidget {
  final String? logoUrl;
  final String businessName;
  final VoidCallback onPickLogo;
  final bool isEditing;
  const _LogoSection({
    required this.logoUrl,
    required this.businessName,
    required this.onPickLogo,
    required this.isEditing,
  });

  @override
  Widget build(BuildContext context) {
    final initials = businessName.isNotEmpty
        ? businessName.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : 'B';

    return Center(
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 110,
                height: 110,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryContainer,
                  border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3), width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: logoUrl != null && logoUrl!.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: logoUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (ctx, url, err) => Center(
                            child: Text(initials,
                                style: const TextStyle(
                                    fontSize: 36,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary)),
                          ),
                        )
                      : Center(
                          child: Text(initials,
                              style: const TextStyle(
                                  fontSize: 36,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary)),
                        ),
                ),
              ),
              if (isEditing)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: onPickLogo,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.camera_alt_rounded,
                          color: Colors.white, size: 18),
                    ),
                  ),
                ),
            ],
          ),
          if (isEditing) ...[
            const SizedBox(height: 8),
            Text('Tap camera to change logo',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ],
      ),
    );
  }
}

// ── Section Card ──────────────────────────────────────────────────────────────

class _SectionCard extends StatelessWidget {
  final String label;
  final Color color;
  final Color borderColor;
  final List<Widget> children;

  const _SectionCard({
    required this.label,
    required this.color,
    required this.borderColor,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            label.toUpperCase(),
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}
