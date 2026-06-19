import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/worker_model.dart';
import '../providers/workers_provider.dart';

class WorkerFormScreen extends ConsumerStatefulWidget {
  final WorkerModel? worker; // null = Add, non-null = Edit

  const WorkerFormScreen({super.key, this.worker});

  @override
  ConsumerState<WorkerFormScreen> createState() => _WorkerFormScreenState();
}

class _WorkerFormScreenState extends ConsumerState<WorkerFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _numberController;
  late TextEditingController _addressController;
  late TextEditingController _rateController;

  String _selectedStatus = 'active';

  static const String _fixedWorkerType = 'raw_bangles';

  final List<Map<String, dynamic>> _statusOptions = [
    {
      'value': 'active',
      'label': 'Active',
      'icon': Icons.check_circle_rounded,
      'color': Color(0xFF10B981),
    },
    {
      'value': 'vacation',
      'label': 'Vacation',
      'icon': Icons.beach_access_rounded,
      'color': Color(0xFFF59E0B),
    },
    {
      'value': 'fired',
      'label': 'Fired',
      'icon': Icons.cancel_rounded,
      'color': Color(0xFFEF4444),
    },
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.worker?.name ?? '');
    _numberController =
        TextEditingController(text: widget.worker?.contact ?? '');
    _addressController =
        TextEditingController(text: widget.worker?.address ?? '');
    _rateController = TextEditingController(
        text: widget.worker != null ? widget.worker!.rate.toString() : '');
    if (widget.worker != null) {
      _selectedStatus = widget.worker!.status;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _addressController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    final workerId = widget.worker?.id ?? const Uuid().v4();
    final rate = double.tryParse(_rateController.text.trim()) ?? 0.0;

    final workerData = WorkerModel(
      id: workerId,
      karigarId: widget.worker?.karigarId,
      name: _nameController.text.trim(),
      contact: _numberController.text.trim().isEmpty
          ? null
          : _numberController.text.trim(),
      address: _addressController.text.trim().isEmpty
          ? null
          : _addressController.text.trim(),
      workerType: _fixedWorkerType,
      rate: rate,
      status: _selectedStatus,
      createdAt: widget.worker?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final actionNotifier = ref.read(workerActionProvider.notifier);
    final bool success = widget.worker == null
        ? await actionNotifier.createWorker(workerData)
        : await actionNotifier.updateWorker(workerData);

    if (success && mounted) {
      ref.invalidate(workersProvider);
      ref.invalidate(workersByStageProvider('raw_bangles'));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Karigar ${widget.worker == null ? 'added' : 'updated'} successfully'),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
      context.pop();
    } else if (mounted) {
      final error = ref.read(workerActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(formatNetworkError(error.toString())),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(workerActionProvider);
    final isLoading = actionState.isLoading;
    final isEdit = widget.worker != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Karigar' : 'Add Karigar',
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w700,
            fontSize: 22,
            letterSpacing: -0.5,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          children: [
            // ── Karigar ID (Read-only) ─────────────────────────────────
            if (isEdit && widget.worker!.karigarId != null)
              _buildReadOnlyField(
                label: 'Karigar ID',
                value: 'KRG-${widget.worker!.karigarId!.toString().padLeft(4, '0')}',
                icon: Icons.badge_rounded,
                hint: 'Auto-assigned, cannot be changed',
              ),

            // ── Fixed Type Badge ───────────────────────────────────────
            _buildInfoBadge(
              label: 'Type',
              value: 'Raw Bangles',
              icon: Icons.lens_blur_rounded,
              color: const Color(0xFFF3E5F5),
              iconColor: Colors.purple.shade700,
            ),
            const SizedBox(height: 20),

            // ── Name ───────────────────────────────────────────────────
            _buildSectionLabel('Karigar Details'),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _nameController,
              label: 'Full Name',
              icon: Icons.person_rounded,
              enabled: !isLoading,
              maxLength: 50,
              validator: Validators.karigarName,
            ),
            const SizedBox(height: 16),

            // ── Phone Number (Optional) ────────────────────────────────
            _buildTextField(
              controller: _numberController,
              label: 'Phone Number (Optional)',
              icon: Icons.phone_rounded,
              keyboardType: TextInputType.phone,
              enabled: !isLoading,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.phone,
            ),
            const SizedBox(height: 16),

            // ── Address (Optional) ─────────────────────────────────────
            _buildTextField(
              controller: _addressController,
              label: 'Address (Optional)',
              icon: Icons.location_on_rounded,
              enabled: !isLoading,
              maxLines: 2,
            ),
            const SizedBox(height: 24),

            // ── Karigar Rate ───────────────────────────────────────────
            _buildSectionLabel('Rate'),
            const SizedBox(height: 12),
            _buildTextField(
              controller: _rateController,
              label: 'Rate per kg (₹)',
              icon: Icons.currency_rupee_rounded,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              enabled: !isLoading,
              validator: (v) =>
                  Validators.nonNegativeNumber(v, fieldName: 'Rate'),
              helperText: 'Default rate used when giving/receiving work',
            ),
            const SizedBox(height: 24),

            // ── Status ────────────────────────────────────────────────
            _buildSectionLabel('Status'),
            const SizedBox(height: 12),
            _buildStatusSelector(isLoading),
            const SizedBox(height: 40),

            // ── Save Button ───────────────────────────────────────────
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: isLoading ? null : _submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Text(
                        isEdit ? 'Update Karigar' : 'Save Karigar',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Widget _buildSectionLabel(String label) {
    return Text(
      label.toUpperCase(),
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.black45,
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool enabled = true,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    String? helperText,
    int maxLines = 1,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      validator: validator,
      maxLines: maxLines,
      maxLength: maxLength,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        prefixIcon: Icon(icon, color: Colors.black45),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.primary, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    required IconData icon,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.blue.shade400, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                        fontSize: 11, color: Colors.blue, letterSpacing: 0.5),
                  ),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                      letterSpacing: 1,
                    ),
                  ),
                  if (hint != null)
                    Text(hint,
                        style: const TextStyle(
                            fontSize: 11, color: Colors.black38)),
                ],
              ),
            ),
            const Icon(Icons.lock_rounded, size: 16, color: Colors.blue),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoBadge({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
    required Color iconColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 13, color: Colors.black54),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: iconColor),
                const SizedBox(width: 6),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: iconColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            '(fixed)',
            style: TextStyle(fontSize: 11, color: Colors.black38),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusSelector(bool isLoading) {
    return Row(
      children: _statusOptions.map((option) {
        final isSelected = _selectedStatus == option['value'];
        final color = option['color'] as Color;
        return Expanded(
          child: GestureDetector(
            onTap: isLoading
                ? null
                : () => setState(() => _selectedStatus = option['value']),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: isSelected ? color.withValues(alpha: 0.12) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected ? color : const Color(0xFFE5E7EB),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    option['icon'] as IconData,
                    color: isSelected ? color : Colors.black38,
                    size: 22,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    option['label'] as String,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.bold
                          : FontWeight.normal,
                      color: isSelected ? color : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
