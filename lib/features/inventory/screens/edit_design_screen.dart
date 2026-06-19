import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/design_model.dart';
import '../repositories/designs_repository.dart';
import 'package:cached_network_image/cached_network_image.dart';

class EditDesignScreen extends ConsumerStatefulWidget {
  final DesignModel design;

  const EditDesignScreen({super.key, required this.design});

  @override
  ConsumerState<EditDesignScreen> createState() => _EditDesignScreenState();
}

class _EditDesignScreenState extends ConsumerState<EditDesignScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _numberController;

  late Set<String> _selectedSizes;
  late Map<String, TextEditingController> _sizeWeightControllers;

  final List<int> _setSizes = [2, 3, 4, 6];
  int? _selectedSetSize;

  XFile? _pickedImage;
  bool _isLoading = false;
  bool _removeExistingPhoto = false;

  final _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final d = widget.design;
    _nameController = TextEditingController(text: d.nameEn);
    _numberController = TextEditingController(text: d.designNumber);
    _selectedSetSize = d.setSize;
    _selectedSizes = Set.from(d.availableSizes);

    // Pre-fill size weight controllers
    _sizeWeightControllers = {};
    for (final size in _selectedSizes) {
      final w = d.sizeWeights[size];
      _sizeWeightControllers[size] =
          TextEditingController(text: w != null ? w.toStringAsFixed(2) : '');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    for (final c in _sizeWeightControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerForSize(String size) {
    return _sizeWeightControllers.putIfAbsent(size, () => TextEditingController());
  }

  void _toggleSize(String size, bool selected) {
    setState(() {
      if (selected) {
        _selectedSizes.add(size);
        _controllerForSize(size);
      } else {
        _selectedSizes.remove(size);
        _sizeWeightControllers[size]?.dispose();
        _sizeWeightControllers.remove(size);
      }
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1200,
    );
    if (picked != null) {
      setState(() {
        _pickedImage = picked;
        _removeExistingPhoto = false;
      });
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.textHint,
                  borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_pickedImage != null || widget.design.photoUrl != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text('Remove photo',
                    style: TextStyle(color: AppColors.error)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _pickedImage = null;
                    _removeExistingPhoto = true;
                  });
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSetSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a set size')));
      return;
    }
    if (_selectedSizes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select at least one size')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final repo = ref.read(designsRepositoryProvider);

      String? photoUrl = widget.design.photoUrl;
      if (_pickedImage != null) {
        photoUrl = await repo.uploadDesignPhoto(_pickedImage!.path);
      } else if (_removeExistingPhoto) {
        photoUrl = null;
      }

      final Map<String, double> sizeWeights = {};
      for (final size in _selectedSizes) {
        final val = double.tryParse(_sizeWeightControllers[size]?.text ?? '');
        if (val != null && val > 0) sizeWeights[size] = val;
      }

      final data = {
        'name_en': _nameController.text.trim(),
        'photo_url': photoUrl,
        'available_sizes': _selectedSizes.toList(),
        'size_weights': sizeWeights.isEmpty ? null : sizeWeights,
        'set_size': _selectedSetSize,
      };

      await ref.read(designsProvider.notifier).updateDesign(widget.design.id, data);

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Design updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(formatNetworkError(e))));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingPhotoUrl = widget.design.photoUrl;
    final showExistingPhoto =
        existingPhotoUrl != null && !_removeExistingPhoto && _pickedImage == null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Edit Design', style: AppTextStyles.headlineSmall),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Photo ─────────────────────────────────────────────────────
              GestureDetector(
                onTap: _showImageSourceSheet,
                child: Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: AppColors.textHint.withValues(alpha: 0.4)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _pickedImage != null
                      ? Image.file(File(_pickedImage!.path), fit: BoxFit.cover)
                      : showExistingPhoto
                          ? Stack(
                              fit: StackFit.expand,
                              children: [
                                CachedNetworkImage(
                                    imageUrl: existingPhotoUrl,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => const Icon(
                                        Icons.broken_image,
                                        size: 48)),
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Material(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(20),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: _showImageSourceSheet,
                                      child: const Padding(
                                        padding: EdgeInsets.all(6),
                                        child: Icon(Icons.edit,
                                            color: Colors.white, size: 18),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_a_photo_outlined,
                                    size: 40, color: AppColors.textHint),
                                const SizedBox(height: 8),
                                Text('Tap to add photo',
                                    style: AppTextStyles.bodySmall
                                        .copyWith(color: AppColors.textHint)),
                              ],
                            ),
                ),
              ),

              const SizedBox(height: 20),

              // ── Name ──────────────────────────────────────────────────────
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Design Name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Number (read-only) ─────────────────────────────────────────
              TextFormField(
                controller: _numberController,
                enabled: false,
                decoration: const InputDecoration(
                  labelText: 'Design Number (cannot be changed)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),

              // ── Available sizes + per-size weights ────────────────────────
              Text('Available Sizes & Weights', style: AppTextStyles.titleMedium),
              const SizedBox(height: 4),
              Text(
                'Check/uncheck sizes and enter per-bangle weight in grams.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              ...kAllBangleSizes.map((size) {
                final isSelected = _selectedSizes.contains(size);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      value: isSelected,
                      onChanged: (val) => _toggleSize(size, val ?? false),
                      title: Text(size, style: AppTextStyles.bodyMedium),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                    if (isSelected) ...[
                      Padding(
                        padding: const EdgeInsets.only(
                            left: 16, right: 8, bottom: 12),
                        child: TextFormField(
                          controller: _controllerForSize(size),
                          decoration: InputDecoration(
                            labelText: 'Weight per bangle for $size (grams)',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          validator: (v) {
                            if (v == null || v.isEmpty)
                              return 'Enter weight for $size';
                            if (double.tryParse(v) == null)
                              return 'Invalid number';
                            return null;
                          },
                        ),
                      ),
                    ],
                  ],
                );
              }),

              const SizedBox(height: 24),

              // ── Set size ──────────────────────────────────────────────────
              Text('Set Size', style: AppTextStyles.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _setSizes.map((size) {
                  return ChoiceChip(
                    label: Text(size.toString()),
                    selected: _selectedSetSize == size,
                    onSelected: (sel) {
                      if (sel) setState(() => _selectedSetSize = size);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),

              // ── Submit ────────────────────────────────────────────────────
              ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Changes', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
