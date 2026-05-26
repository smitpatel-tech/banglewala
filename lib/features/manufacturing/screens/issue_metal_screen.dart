import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../shared/models/karigar_metal_given_model.dart';
import '../providers/metal_management_provider.dart';
import '../providers/workers_provider.dart';

class IssueMetalScreen extends ConsumerStatefulWidget {
  final String? initialWorkerId;
  const IssueMetalScreen({super.key, this.initialWorkerId});

  @override
  ConsumerState<IssueMetalScreen> createState() => _IssueMetalScreenState();
}

class _IssueMetalScreenState extends ConsumerState<IssueMetalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _weightController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  String? _selectedWorkerId;
  String? _selectedPurchaseId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedWorkerId = widget.initialWorkerId;
  }

  @override
  void dispose() {
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWorkerId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a Karigar')),
      );
      return;
    }

    final weight = double.parse(_weightController.text);

    final issueRecord = KarigarMetalGivenModel(
      id: const Uuid().v4(),
      workerId: _selectedWorkerId!,
      date: _selectedDate,
      weightKg: weight,
      purchaseRefId: _selectedPurchaseId,
      notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
      createdAt: DateTime.now(),
    );
    setState(() => _isSubmitting = true);

    final errorMessage = await ref.read(metalManagementActionProvider.notifier).issueMetalToKarigar(issueRecord);

    if (mounted) setState(() => _isSubmitting = false);

    if (errorMessage == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Metal issued successfully')),
      );
      Navigator.of(context).pop();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to issue metal:\n$errorMessage'),
          duration: const Duration(seconds: 5),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(workersByStageProvider('raw_bangles'));
    final purchasesAsync = ref.watch(metalPurchasesProvider);
    final isLoading = ref.watch(metalManagementActionProvider).isLoading;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Issue Metal to Karigar',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Karigar Selection
                if (widget.initialWorkerId == null)
                  workersAsync.when(
                    loading: () => const CircularProgressIndicator(),
                    error: (e, _) => Text('Error loading workers: $e'),
                    data: (workers) {
                      return DropdownButtonFormField<String>(
                        value: _selectedWorkerId,
                        decoration: InputDecoration(
                          labelText: 'Select Karigar',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          prefixIcon: const Icon(Icons.person),
                        ),
                        items: workers.map((w) {
                          return DropdownMenuItem(value: w.id, child: Text(w.name));
                        }).toList(),
                        onChanged: (val) {
                          setState(() => _selectedWorkerId = val);
                        },
                        validator: (value) => value == null ? 'Please select a karigar' : null,
                      );
                    },
                  ),
                if (widget.initialWorkerId == null)
                  const SizedBox(height: 20),

                // Date Picker
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Date',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(DateFormat('dd MMM yyyy').format(_selectedDate)),
                        const Icon(Icons.calendar_today, size: 20, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // Weight
                TextFormField(
                  controller: _weightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Weight Issued (kg)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.scale),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) return 'Required';
                    final val = double.tryParse(value);
                    if (val == null) return 'Invalid number';
                    
                    if (_selectedPurchaseId != null && purchasesAsync.value != null) {
                      try {
                        final selectedPurchase = purchasesAsync.value!.firstWhere((p) => p.id == _selectedPurchaseId);
                        if (val > selectedPurchase.availableWeightKg) {
                          return 'Only ${selectedPurchase.availableWeightKg.toStringAsFixed(3)}kg available in this batch';
                        }
                      } catch (_) {}
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                // Optional Purchase Ref
                purchasesAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (e, _) => const SizedBox.shrink(),
                  data: (purchases) {
                    return DropdownButtonFormField<String?>(
                      value: _selectedPurchaseId,
                      decoration: InputDecoration(
                        labelText: 'Select Metal Purchase (Required)',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: const Icon(Icons.inventory_2),
                      ),
                      isExpanded: true,
                      validator: (value) => value == null ? 'Please select a metal purchase batch' : null,
                      items: [
                        ...purchases.where((p) => p.availableWeightKg > 0).map((p) {
                          return DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              '${p.supplierName} - ${p.metalLabel} (${p.availableWeightKg.toStringAsFixed(3)}kg available)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setState(() => _selectedPurchaseId = val);
                      },
                    );
                  },
                ),
                const SizedBox(height: 20),

                // Notes
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'Notes (Optional)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    prefixIcon: const Icon(Icons.notes),
                  ),
                ),
                const SizedBox(height: 32),

                // Submit
                ElevatedButton(
                  onPressed: (isLoading || _isSubmitting) ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: (isLoading || _isSubmitting)
                      ? const SizedBox(
                          width: 24, height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Issue Metal', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
