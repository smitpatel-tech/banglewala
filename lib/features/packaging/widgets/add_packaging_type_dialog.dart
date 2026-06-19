import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_colors.dart';
import '../models/packaging_type_model.dart';
import '../providers/packaging_types_provider.dart';

/// Dialog/sheet to add or edit a Packaging Type (e.g. Box, Loose).
class AddPackagingTypeDialog extends ConsumerStatefulWidget {
  final PackagingTypeModel? existing;
  const AddPackagingTypeDialog({super.key, this.existing});

  @override
  ConsumerState<AddPackagingTypeDialog> createState() =>
      _AddPackagingTypeDialogState();
}

class _AddPackagingTypeDialogState
    extends ConsumerState<AddPackagingTypeDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _priceCtrl = TextEditingController(
      text: widget.existing != null
          ? widget.existing!.pricePerJodi.toStringAsFixed(
              widget.existing!.pricePerJodi.truncateToDouble() ==
                      widget.existing!.pricePerJodi
                  ? 0
                  : 2)
          : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameCtrl.text.trim();
    final price = double.tryParse(_priceCtrl.text.replaceAll(',', '.')) ?? 0;

    final type = PackagingTypeModel(
      id: widget.existing?.id ?? const Uuid().v4(),
      name: name,
      pricePerJodi: price,
      isActive: true,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final notifier = ref.read(packagingTypeActionProvider.notifier);
    final bool ok;
    if (_isEditing) {
      ok = await notifier.updateType(type);
    } else {
      ok = await notifier.createType(type);
    }

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      final err = ref.read(packagingTypeActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(formatNetworkError(err)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionState = ref.watch(packagingTypeActionProvider);
    final isLoading = actionState.isLoading;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.stagePackaging.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.inventory_2_rounded,
                    color: AppColors.stagePackaging,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _isEditing ? 'Edit Packaging Type' : 'Add Packaging Type',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Define a packaging type and its cost per jodi.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black.withValues(alpha: 0.5),
              ),
            ),
            const SizedBox(height: 20),

            // Name field
            TextFormField(
              controller: _nameCtrl,
              enabled: !isLoading,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Type Name (e.g. Box, Loose)',
                prefixIcon: const Icon(Icons.label_outline,
                    color: AppColors.textSecondary),
                filled: true,
                fillColor: Colors.white,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: AppColors.stagePackaging, width: 2)),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Name is required';
                return null;
              },
            ),
            const SizedBox(height: 14),

            // Price per jodi field
            TextFormField(
              controller: _priceCtrl,
              enabled: !isLoading,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Price per Jodi (₹)',
                prefixIcon: const Icon(Icons.currency_rupee_rounded,
                    color: AppColors.textSecondary),
                filled: true,
                fillColor: Colors.white,
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                        color: AppColors.stagePackaging, width: 2)),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Price is required';
                final val = double.tryParse(v.replaceAll(',', '.'));
                if (val == null || val < 0) return 'Enter a valid price';
                return null;
              },
            ),
            const SizedBox(height: 24),

            // Submit button
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: isLoading ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.stagePackaging,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.white),
                      )
                    : Text(
                        _isEditing ? 'Update Type' : 'Add Type',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
