import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/worker_model.dart';
import '../providers/polish_providers.dart';

class PolishKarigarFormScreen extends ConsumerStatefulWidget {
  final WorkerModel? worker; // null = Add mode

  const PolishKarigarFormScreen({super.key, this.worker});

  @override
  ConsumerState<PolishKarigarFormScreen> createState() =>
      _PolishKarigarFormScreenState();
}

class _PolishKarigarFormScreenState
    extends ConsumerState<PolishKarigarFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _rateCtrl;
  late final TextEditingController _notesCtrl;

  String _status = 'active';

  static const List<Map<String, dynamic>> _statusOptions = [
    {
      'value': 'active',
      'label': 'Active',
      'icon': Icons.check_circle_rounded,
      'color': Color(0xFF10B981),
    },
    {
      'value': 'vacation',
      'label': 'On Leave',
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
    final w = widget.worker;
    _nameCtrl    = TextEditingController(text: w?.name ?? '');
    _phoneCtrl   = TextEditingController(text: w?.contact ?? '');
    _addressCtrl = TextEditingController(text: w?.address ?? '');
    _rateCtrl    = TextEditingController(
        text: w != null
            ? (w.rate % 1 == 0
                ? w.rate.toStringAsFixed(0)
                : w.rate.toString())
            : '');
    _notesCtrl   = TextEditingController(text: w?.notes ?? '');
    if (w != null) _status = w.status;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _rateCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final profile = ref.read(currentProfileProvider);
    final workerId = widget.worker?.id ?? const Uuid().v4();
    final rate = double.tryParse(_rateCtrl.text.trim()) ?? 0.0;

    final workerData = WorkerModel(
      id:         workerId,
      karigarId:  widget.worker?.karigarId,
      name:       _nameCtrl.text.trim(),
      contact:    _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      address:    _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
      workerType: 'polish',
      rate:       rate,
      status:     _status,
      notes:      _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      createdBy:  profile?.id,
      createdAt:  widget.worker?.createdAt ?? DateTime.now(),
      updatedAt:  DateTime.now(),
    );

    final notifier = ref.read(polishWorkerActionProvider.notifier);
    final bool ok = widget.worker == null
        ? await notifier.createWorker(workerData)
        : await notifier.updateWorker(workerData);

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'Karigar ${widget.worker == null ? 'added' : 'updated'} successfully ✓'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ));
      context.pop();
    } else {
      final error = ref.read(polishWorkerActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(formatNetworkError(error)),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(polishWorkerActionProvider);
    final isLoading   = actionState.isLoading;
    final isEdit      = widget.worker != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          isEdit ? 'Edit Karigar' : 'Add Polish Karigar',
          style: const TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.w700,
              fontSize: 20,
              letterSpacing: -0.3),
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
            // ── Karigar ID badge (edit mode only) ─────────────────────────
            if (isEdit && widget.worker!.karigarId != null)
              _readOnlyField(
                label: 'Karigar ID',
                value:
                    'KRG-${widget.worker!.karigarId!.toString().padLeft(4, '0')}',
                icon: Icons.badge_rounded,
              ),

            // ── Type badge ────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Row(children: [
                const Text('Type: ',
                    style: TextStyle(fontSize: 13, color: Colors.black54)),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.stagePolish.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.auto_awesome_rounded,
                        size: 14, color: AppColors.stagePolish),
                    const SizedBox(width: 6),
                    Text('Polish',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.stagePolish)),
                  ]),
                ),
                const SizedBox(width: 8),
                const Text('(fixed)',
                    style: TextStyle(fontSize: 11, color: Colors.black38)),
              ]),
            ),

            // ── Name ──────────────────────────────────────────────────────
            _sectionLabel('KARIGAR DETAILS'),
            const SizedBox(height: 12),
            _textField(
              controller: _nameCtrl,
              label: 'Full Name',
              icon: Icons.person_rounded,
              enabled: !isLoading,
              maxLength: 50,
              validator: Validators.karigarName,
            ),
            const SizedBox(height: 16),

            // ── Phone ─────────────────────────────────────────────────────
            _textField(
              controller: _phoneCtrl,
              label: 'Phone Number (Optional)',
              icon: Icons.phone_rounded,
              keyboard: TextInputType.phone,
              enabled: !isLoading,
              maxLength: 10,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              validator: Validators.phone,
            ),
            const SizedBox(height: 16),

            // ── Address ───────────────────────────────────────────────────
            _textField(
              controller: _addressCtrl,
              label: 'Address (Optional)',
              icon: Icons.location_on_rounded,
              enabled: !isLoading,
              maxLines: 2,
            ),
            const SizedBox(height: 24),

            // ── Rate ──────────────────────────────────────────────────────
            _sectionLabel('RATE'),
            const SizedBox(height: 12),
            _textField(
              controller: _rateCtrl,
              label: 'Rate per Set (₹)',
              icon: Icons.currency_rupee_rounded,
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              enabled: !isLoading,
              helperText: 'Amount paid per complete set of polished bangles',
              validator: (v) =>
                  Validators.nonNegativeNumber(v, fieldName: 'Rate'),
            ),
            const SizedBox(height: 24),

            // ── Notes ─────────────────────────────────────────────────────
            _textField(
              controller: _notesCtrl,
              label: 'Notes (Optional)',
              icon: Icons.notes_rounded,
              enabled: !isLoading,
              maxLines: 2,
            ),
            const SizedBox(height: 24),

            // ── Status ────────────────────────────────────────────────────
            _sectionLabel('STATUS'),
            const SizedBox(height: 12),
            Row(
              children: _statusOptions.map((opt) {
                final isSelected = _status == opt['value'];
                final color = opt['color'] as Color;
                return Expanded(
                  child: GestureDetector(
                    onTap: isLoading
                        ? null
                        : () => setState(
                            () => _status = opt['value'] as String),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? color.withValues(alpha: 0.12)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? color : const Color(0xFFE5E7EB),
                          width: isSelected ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(opt['icon'] as IconData,
                              color: isSelected ? color : Colors.black38,
                              size: 22),
                          const SizedBox(height: 4),
                          Text(
                            opt['label'] as String,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color:
                                    isSelected ? color : Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 40),

            // ── Save Button ────────────────────────────────────────────────
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.stagePolish,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white)))
                    : Text(
                        isEdit ? 'Update Karigar' : 'Save Karigar',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  Widget _sectionLabel(String label) => Text(
        label,
        style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.black45,
            letterSpacing: 0.8),
      );

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool enabled = true,
    TextInputType? keyboard,
    String? Function(String?)? validator,
    String? helperText,
    int maxLines = 1,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboard,
      validator: validator,
      maxLines: maxLines,
      maxLength: maxLength,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        helperMaxLines: 2,
        prefixIcon: Icon(icon, color: Colors.black45, size: 20),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14),
            borderSide:
                BorderSide(color: AppColors.stagePolish, width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _readOnlyField({
    required String label,
    required String value,
    required IconData icon,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(children: [
          Icon(icon, color: Colors.blue.shade400, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11, color: Colors.blue, letterSpacing: 0.5)),
                Text(value,
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87)),
              ],
            ),
          ),
          const Icon(Icons.lock_rounded, size: 14, color: Colors.blue),
        ]),
      ),
    );
  }
}
