import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/design_model.dart';
import '../models/manual_stock_model.dart';
import '../providers/stock_providers.dart';
import '../repositories/designs_repository.dart';

class AddStockScreen extends ConsumerStatefulWidget {
  const AddStockScreen({super.key});

  @override
  ConsumerState<AddStockScreen> createState() => _AddStockScreenState();
}

class _AddStockScreenState extends ConsumerState<AddStockScreen> {
  final _formKey = GlobalKey<FormState>();

  // Design
  DesignModel? _selectedDesign;
  final _designSearchController = TextEditingController();
  bool _designDropdownOpen = false;
  List<DesignModel> _filteredDesigns = [];

  // Sizes
  final List<_SizeEntry> _sizeEntries = [_SizeEntry()];

  // Price & Section & Notes
  final _priceController = TextEditingController();
  String? _selectedSection;
  final _notesController = TextEditingController();

  static const _sections = ['A', 'B', 'C', 'D'];
  static const _availableSizes = kAllBangleSizes;

  @override
  void dispose() {
    _designSearchController.dispose();
    _priceController.dispose();
    _notesController.dispose();
    for (final e in _sizeEntries) {
      e.dispose();
    }
    super.dispose();
  }

  void _onDesignSearchChanged(List<DesignModel> allDesigns, String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredDesigns = allDesigns;
      } else {
        final q = query.toLowerCase();
        _filteredDesigns = allDesigns.where((d) {
          return d.nameEn.toLowerCase().contains(q) ||
              d.designNumber.toLowerCase().contains(q);
        }).toList();
      }
      _designDropdownOpen = true;
    });
  }

  void _selectDesign(DesignModel design) {
    setState(() {
      _selectedDesign = design;
      _designSearchController.text =
          '${design.nameEn}  •  #${design.designNumber}';
      _designDropdownOpen = false;
    });
  }

  void _addSizeEntry() {
    setState(() => _sizeEntries.add(_SizeEntry()));
  }

  void _removeSizeEntry(int index) {
    setState(() {
      _sizeEntries[index].dispose();
      _sizeEntries.removeAt(index);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDesign == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a design')),
      );
      return;
    }

    // Build size jodi map and validate at least one valid entry
    final Map<String, double> sizesJodi = {};
    for (final entry in _sizeEntries) {
      final size = entry.selectedSize;
      final qty = double.tryParse(entry.qtyController.text.trim());
      if (size != null && qty != null && qty > 0) {
        sizesJodi[size] = (sizesJodi[size] ?? 0) + qty;
      }
    }

    if (sizesJodi.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Please add at least one size with a valid quantity')),
      );
      return;
    }

    final priceText = _priceController.text.trim();
    final avgPrice =
        priceText.isEmpty ? null : double.tryParse(priceText);

    final entry = ManualStockModel(
      id: '',
      designId: _selectedDesign!.id,
      designName: _selectedDesign!.nameEn,
      designNumber: _selectedDesign!.designNumber,
      designPhotoUrl: _selectedDesign!.photoUrl,
      sizesJodi: sizesJodi,
      avgPricePerJodi: avgPrice,
      section: _selectedSection,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: DateTime.now(),
    );

    final ok = await ref.read(addManualStockProvider.notifier).add(entry);
    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Stock added successfully'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final designsAsync = ref.watch(designsProvider);
    final actionState = ref.watch(addManualStockProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        title: Text('Add Stock', style: AppTextStyles.cardTitle),
        centerTitle: true,
      ),
      body: designsAsync.when(
        loading: () =>
            const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load designs: $e')),
        data: (allDesigns) {
          if (_filteredDesigns.isEmpty && !_designDropdownOpen) {
            _filteredDesigns = allDesigns;
          }

          return GestureDetector(
            onTap: () {
              FocusScope.of(context).unfocus();
              setState(() => _designDropdownOpen = false);
            },
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Design Section ───────────────────────────────────────
                  _SectionHeader(
                      icon: Icons.design_services_rounded,
                      title: 'Design'),
                  const SizedBox(height: 12),
                  _DesignSearchField(
                    controller: _designSearchController,
                    selectedDesign: _selectedDesign,
                    isOpen: _designDropdownOpen,
                    filteredDesigns: _filteredDesigns,
                    onChanged: (q) =>
                        _onDesignSearchChanged(allDesigns, q),
                    onSelect: _selectDesign,
                    onTap: () {
                      setState(() {
                        _designDropdownOpen = true;
                        if (_selectedDesign != null) {
                          _designSearchController.clear();
                          _selectedDesign = null;
                          _filteredDesigns = allDesigns;
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 24),

                  // ── Size Breakdown Section ────────────────────────────────
                  Row(
                    children: [
                      const Icon(Icons.straighten_rounded,
                          color: AppColors.primary, size: 18),
                      const SizedBox(width: 8),
                      Text('Size Breakdown',
                          style: AppTextStyles.sectionTitle.copyWith(
                              fontSize: 15)),
                      const Spacer(),
                      Text('* min 1 size required',
                          style: AppTextStyles.metadata),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ..._sizeEntries.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final e = entry.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _SizeEntryRow(
                        entry: e,
                        usedSizes: _sizeEntries
                            .where((x) => x != e)
                            .map((x) => x.selectedSize)
                            .whereType<String>()
                            .toSet(),
                        availableSizes: _availableSizes,
                        canRemove: _sizeEntries.length > 1,
                        onRemove: () => _removeSizeEntry(idx),
                        onChanged: () => setState(() {}),
                      ),
                    );
                  }),
                  TextButton.icon(
                    onPressed: _sizeEntries.length < _availableSizes.length
                        ? _addSizeEntry
                        : null,
                    icon: const Icon(Icons.add_circle_outline_rounded,
                        size: 18),
                    label: const Text('Add Size'),
                    style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary),
                  ),
                  const SizedBox(height: 8),

                  // ── Price Section ─────────────────────────────────────────
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 16),
                  _SectionHeader(
                      icon: Icons.currency_rupee_rounded,
                      title: 'Avg Price / Jodi (Optional)'),
                  const SizedBox(height: 12),
                  _StyledTextField(
                    controller: _priceController,
                    hint: 'e.g. 250.00',
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d*')),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // ── Storage Section ────────────────────────────────────────
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 16),
                  _SectionHeader(
                      icon: Icons.warehouse_rounded,
                      title: 'Storage Section (Optional)'),
                  const SizedBox(height: 4),
                  Text(
                    'Select the physical section where this stock is kept.',
                    style: AppTextStyles.metadata,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: _sections.map((s) {
                      final selected = _selectedSection == s;
                      return Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _selectedSection =
                                selected ? null : s;
                          }),
                          child: AnimatedContainer(
                            duration:
                                const Duration(milliseconds: 150),
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.primary
                                  : AppColors.surface,
                              borderRadius:
                                  BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? AppColors.primary
                                    : AppColors.border,
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                s,
                                style: AppTextStyles.sectionTitle
                                    .copyWith(
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textSecondary,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 24),

                  // ── Notes Section ──────────────────────────────────────────
                  const Divider(color: AppColors.border),
                  const SizedBox(height: 16),
                  _SectionHeader(
                      icon: Icons.notes_rounded,
                      title: 'Notes (Optional)'),
                  const SizedBox(height: 12),
                  _StyledTextField(
                    controller: _notesController,
                    hint: 'Any additional notes...',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 32),

                  // ── Error display ──────────────────────────────────────────
                  if (actionState.error != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.errorLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        formatNetworkError(actionState.error),
                        style: AppTextStyles.metadata
                            .copyWith(color: AppColors.error),
                      ),
                    ),

                  // ── Submit ─────────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed:
                          actionState.isLoading ? null : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: actionState.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text('Add to Stock',
                              style: AppTextStyles.bodyMediumMedium
                                  .copyWith(color: Colors.white,
                                      fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ── Design Search Field ─────────────────────────────────────────────────────

class _DesignSearchField extends StatelessWidget {
  final TextEditingController controller;
  final DesignModel? selectedDesign;
  final bool isOpen;
  final List<DesignModel> filteredDesigns;
  final ValueChanged<String> onChanged;
  final ValueChanged<DesignModel> onSelect;
  final VoidCallback onTap;

  const _DesignSearchField({
    required this.controller,
    required this.selectedDesign,
    required this.isOpen,
    required this.filteredDesigns,
    required this.onChanged,
    required this.onSelect,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selectedDesign != null
                    ? AppColors.primary
                    : AppColors.border,
                width: selectedDesign != null ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded,
                    color: selectedDesign != null
                        ? AppColors.primary
                        : AppColors.neutralIndicator,
                    size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: selectedDesign != null
                      ? Text(
                          '${selectedDesign!.nameEn}  •  #${selectedDesign!.designNumber}',
                          style: AppTextStyles.bodyMediumMedium.copyWith(
                              color: AppColors.textPrimary),
                        )
                      : TextField(
                          controller: controller,
                          style: AppTextStyles.bodyMedium,
                          autofocus: isOpen,
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none,
                            hintText: 'Search by name or design number...',
                            hintStyle: AppTextStyles.metadata,
                          ),
                          onChanged: onChanged,
                        ),
                ),
                Icon(
                  isOpen
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: AppColors.neutralIndicator,
                ),
              ],
            ),
          ),
        ),
        if (isOpen && filteredDesigns.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            constraints: const BoxConstraints(maxHeight: 240),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: AppColors.textPrimary.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: filteredDesigns.length,
              itemBuilder: (context, i) {
                final d = filteredDesigns[i];
                return InkWell(
                  onTap: () => onSelect(d),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.design_services_rounded,
                              color: AppColors.primary, size: 18),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.nameEn,
                                  style: AppTextStyles.cardTitle),
                              Text('#${d.designNumber}',
                                  style: AppTextStyles.metadata),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        if (isOpen && filteredDesigns.isEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Center(
              child: Text('No designs found',
                  style: AppTextStyles.metadata),
            ),
          ),
      ],
    );
  }
}

// ── Size Entry Row ─────────────────────────────────────────────────────────────

class _SizeEntry {
  String? selectedSize;
  final TextEditingController qtyController = TextEditingController();
  void dispose() => qtyController.dispose();
}

class _SizeEntryRow extends StatelessWidget {
  final _SizeEntry entry;
  final Set<String> usedSizes;
  final List<String> availableSizes;
  final bool canRemove;
  final VoidCallback onRemove;
  final VoidCallback onChanged;

  const _SizeEntryRow({
    required this.entry,
    required this.usedSizes,
    required this.availableSizes,
    required this.canRemove,
    required this.onRemove,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final options = availableSizes.where((s) {
      return s == entry.selectedSize || !usedSizes.contains(s);
    }).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Size dropdown
        Expanded(
          flex: 2,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: entry.selectedSize,
                hint: Text('Size', style: AppTextStyles.metadata),
                isExpanded: true,
                style: AppTextStyles.bodyMedium,
                items: options
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (val) {
                  entry.selectedSize = val;
                  onChanged();
                },
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Qty input
        Expanded(
          flex: 2,
          child: TextFormField(
            controller: entry.qtyController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            style: AppTextStyles.bodyMedium,
            decoration: InputDecoration(
              hintText: 'Jodi count',
              hintStyle: AppTextStyles.metadata,
              contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                    color: AppColors.primary, width: 1.5),
              ),
              filled: true,
              fillColor: AppColors.surface,
            ),
            onChanged: (_) => onChanged(),
          ),
        ),
        // Remove button
        if (canRemove)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 4),
            child: IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.remove_circle_outline_rounded,
                  color: AppColors.error, size: 22),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                  minWidth: 36, minHeight: 36),
            ),
          )
        else
          const SizedBox(width: 40),
      ],
    );
  }
}

// ── Shared widgets ─────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primary, size: 18),
        const SizedBox(width: 8),
        Text(title,
            style:
                AppTextStyles.sectionTitle.copyWith(fontSize: 15)),
      ],
    );
  }
}

class _StyledTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  const _StyledTextField({
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: AppTextStyles.bodyMedium,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTextStyles.metadata,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        filled: true,
        fillColor: AppColors.surface,
      ),
    );
  }
}
