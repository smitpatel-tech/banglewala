import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../repositories/designs_repository.dart';

class AddDesignScreen extends ConsumerStatefulWidget {
  const AddDesignScreen({super.key});

  @override
  ConsumerState<AddDesignScreen> createState() => _AddDesignScreenState();
}

class _AddDesignScreenState extends ConsumerState<AddDesignScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _numberController = TextEditingController();
  final _weightController = TextEditingController();

  final List<String> _availableSizes = ['2/2', '2/4', '2/6', '2/8'];
  final Set<String> _selectedSizes = {};

  final List<int> _setSizes = [2, 3, 4, 6];
  int? _selectedSetSize;

  XFile? _pickedImage;
  bool _isLoading = false;

  final _imagePicker = ImagePicker();

  @override
  void dispose() {
    _nameController.dispose();
    _numberController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  // ── Image picking ────────────────────────────────────────────────────────────

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 80,
      maxWidth: 1200,
    );
    if (picked != null) {
      setState(() => _pickedImage = picked);
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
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
                borderRadius: BorderRadius.circular(2),
              ),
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
            if (_pickedImage != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text('Remove photo',
                    style: TextStyle(color: AppColors.error)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _pickedImage = null);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ── Submit ───────────────────────────────────────────────────────────────────

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSetSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a set size')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final repo = ref.read(designsRepositoryProvider);

      // Check if design number already exists
      final designNumber = _numberController.text.trim();
      final exists = await repo.checkDesignExists(designNumber);
      if (exists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('A design with this number already exists.')),
          );
        }
        return;
      }

      // Upload photo if selected
      String? photoUrl;
      if (_pickedImage != null) {
        photoUrl = await repo.uploadDesignPhoto(_pickedImage!.path);
      }

      final data = {
        'design_number': designNumber,
        'name_en': _nameController.text.trim(),
        'photo_url': photoUrl,
        'weight_gm': double.tryParse(_weightController.text),
        'available_sizes': _selectedSizes.toList(),
        'set_size': _selectedSetSize,
        'is_active': true,
      };

      await ref.read(designsProvider.notifier).addDesign(data);

      if (mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Design added successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Add Design', style: AppTextStyles.headlineSmall),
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
              // ── Photo picker ──────────────────────────────────────────────
              GestureDetector(
                onTap: _showImageSourceSheet,
                child: Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.textHint.withValues(alpha: 0.4)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _pickedImage != null
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.file(
                              File(_pickedImage!.path),
                              fit: BoxFit.cover,
                            ),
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
                            const SizedBox(height: 4),
                            Text('Camera or Gallery',
                                style: AppTextStyles.labelSmall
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
                validator: (v) =>
                    v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 16),

              // ── Number ────────────────────────────────────────────────────
              TextFormField(
                controller: _numberController,
                decoration: const InputDecoration(
                  labelText: 'Design Number (Unique)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Required';
                  if (int.tryParse(v) == null) return 'Must be a valid number';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // ── Weight ────────────────────────────────────────────────────
              TextFormField(
                controller: _weightController,
                decoration: const InputDecoration(
                  labelText: 'Weight (gm)',
                  border: OutlineInputBorder(),
                ),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Required';
                  if (double.tryParse(v) == null) return 'Must be a valid number';
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // ── Available sizes ───────────────────────────────────────────
              Text('Available Sizes', style: AppTextStyles.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: _availableSizes.map((size) {
                  final isSelected = _selectedSizes.contains(size);
                  return FilterChip(
                    label: Text(size),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedSizes.add(size);
                        } else {
                          _selectedSizes.remove(size);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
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
                    onSelected: (selected) {
                      if (selected) setState(() => _selectedSetSize = size);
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
                    : const Text('Save Design',
                        style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
