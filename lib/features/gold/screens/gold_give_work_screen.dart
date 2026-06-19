import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/worker_model.dart';
import '../models/gold_models.dart';
import '../providers/gold_providers.dart';
import '../utils/gold_calculations.dart';

class GoldGiveWorkScreen extends ConsumerStatefulWidget {
  const GoldGiveWorkScreen({super.key});

  @override
  ConsumerState<GoldGiveWorkScreen> createState() =>
      _GoldGiveWorkScreenState();
}

class _GoldGiveWorkScreenState extends ConsumerState<GoldGiveWorkScreen> {
  final _formKey = GlobalKey<FormState>();

  // ── Selections ─────────────────────────────────────────────────────────────
  WorkerModel?       _selectedWorker;
  GoldBatchSummary?  _selectedBatch;
  DateTime           _assignedDate = DateTime.now();

  // ── Inputs ─────────────────────────────────────────────────────────────────
  final _rateCtrl  = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Per-size weight fields (grams) — default = remaining from polished batch
  final Map<String, TextEditingController> _sizeCtrl = {};
  final Map<String, TextEditingController> _jodiCtrl = {};

  @override
  void dispose() {
    _rateCtrl.dispose();
    _notesCtrl.dispose();
    for (final c in _sizeCtrl.values) { c.dispose(); }
    for (final c in _jodiCtrl.values) { c.dispose(); }
    super.dispose();
  }

  // ─── Populate size weight controllers when batch is selected ───────────────
  void _onBatchSelected(GoldBatchSummary? batch) {
    // Dispose old controllers
    for (final c in _sizeCtrl.values) c.dispose();
    for (final c in _jodiCtrl.values) c.dispose();
    _sizeCtrl.clear();
    _jodiCtrl.clear();

    setState(() {
      _selectedBatch = batch;
      if (batch != null) {
        for (final size in batch.remainingSizeWeights.keys) {
          final remaining = batch.remainingSizeWeights[size] ?? 0;
          if (remaining > 0) {
            final jodi = batch.remainingSizeJodis[size] ?? 0;
            _sizeCtrl[size] = TextEditingController(
                text: remaining.toStringAsFixed(2));
            _jodiCtrl[size] = TextEditingController(
                text: jodi > 0 ? jodi.toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), '') : '');
          }
        }
      }
    });
  }

  // ─── Recalculate Jodi from weight (proportional to remaining) ─────────────
  void _recalcJodi(String size, String weightText) {
    final batch = _selectedBatch;
    if (batch == null) return;
    final srcWeight = batch.sourceSizeWeights[size] ?? 0;
    final srcJodi   = batch.sourceSizeJodis[size] ?? 0;
    if (srcWeight <= 0 || srcJodi <= 0) return;
    final enteredWt = double.tryParse(weightText) ?? 0.0;
    if (enteredWt <= 0) {
      _jodiCtrl[size]?.text = '';
      return;
    }
    // Proportional: jodi = (enteredWt / srcWeight) * srcJodi
    final jodi = (enteredWt / srcWeight) * srcJodi;
    _jodiCtrl[size]?.text = jodi.toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), '');
  }

  // ─── Submit ────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWorker == null) {
      _snack('Please select a gold karigar', isError: true);
      return;
    }

    // Build size_weights_given and size_jodi_given maps
    final sizeWeights = <String, double>{};
    final sizeJodis   = <String, double>{};
    for (final e in _sizeCtrl.entries) {
      final v = double.tryParse(e.value.text) ?? 0;
      if (v > 0) {
        sizeWeights[e.key] = v;
        final j = double.tryParse(_jodiCtrl[e.key]?.text ?? '') ?? 0;
        if (j > 0) sizeJodis[e.key] = j;
      }
    }

    if (sizeWeights.isEmpty) {
      _snack('Enter weight for at least one size', isError: true);
      return;
    }

    final profile = ref.read(currentProfileProvider);
    final rate    = double.tryParse(_rateCtrl.text) ?? _selectedWorker!.rate;

    final tx = GoldTransactionModel(
      id:               const Uuid().v4(),
      workerId:         _selectedWorker!.id,
      sourceBatchId:    _selectedBatch?.batchId,
      designId:         _selectedBatch?.designId,
      status:           'active',
      sizeWeightsGiven: sizeWeights,
      sizeJodiGiven:    sizeJodis,
      weightGiven:      sizeWeights.values.fold<double>(0.0, (a, b) => a + b),
      setsGiven:        sizeJodis.values.fold<double>(0.0, (a, b) => a + b),
      rate:             rate,
      assignedDate:     _assignedDate,
      hisabMonth:       toHisabMonth(_assignedDate),
      notes:            _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      createdBy:        profile?.id,
      createdAt:        DateTime.now(),
    );

    final ok = await ref.read(goldGiveWorkProvider.notifier).giveWork(tx);
    if (!mounted) return;

    if (ok) {
      _snack('Work given successfully! ✓');
      context.pop();
    } else {
      final err = ref.read(goldGiveWorkProvider).error;
      _snack(formatNetworkError(err), isError: true);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(goldWorkersProvider);
    final batchesAsync = ref.watch(goldBatchSummariesProvider);
    final giveState    = ref.watch(goldGiveWorkProvider);
    final isLoading    = giveState.isLoading;

    // Compute total weight & total jodi from size controllers
    double totalWeight = 0;
    double totalJodi   = 0;
    for (final e in _sizeCtrl.entries) {
      totalWeight += double.tryParse(e.value.text) ?? 0;
      totalJodi   += double.tryParse(_jodiCtrl[e.key]?.text ?? '') ?? 0;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Give Gold Work',
            style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w700,
                fontSize: 20)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          children: [
            // ── Step 1: Karigar Selector ───────────────────────────────────
            _sectionLabel('Select Karigar *'),
            const SizedBox(height: 8),
            workersAsync.when(
              data: (workers) => _karigarDropdown(workers, isLoading),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) =>
                  Text(formatNetworkError(e), style: const TextStyle(color: Colors.red)),
            ),

            // Rate field (auto-filled from karigar default, editable)
            if (_selectedWorker != null) ...[
              const SizedBox(height: 16),
              _sectionLabel('Rate per gram (₹)'),
              const SizedBox(height: 8),
              _textField(
                controller: _rateCtrl,
                label: 'Rate per gram (₹)',
                icon: Icons.currency_rupee_rounded,
                keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true),
                enabled: !isLoading,
                helperText: 'Gold karigar rate is per gram',
                validator: (v) => (double.tryParse(v ?? '') == null)
                    ? 'Enter a valid rate'
                    : null,
              ),
            ],

            const SizedBox(height: 20),

            // ── Step 2: Batch Selector ─────────────────────────────────────
            _sectionLabel('Source Batch (Polished Bangles)'),
            const SizedBox(height: 8),
            batchesAsync.when(
              data: (batches) => _batchDropdown(
                  batches.where((b) =>
                      b.batchStatus != GoldBatchStatus.completed &&
                      b.totalRemainingGrams > 0).toList(),
                  isLoading),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(formatNetworkError(e)),
            ),

            const SizedBox(height: 20),

            // ── Step 3: Per-size weight assignment ─────────────────────────
            if (_sizeCtrl.isNotEmpty) ...[
              _sectionLabel('Weight to Give by Size (grams)'),
              const SizedBox(height: 6),
              // Info banner
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.stageGold.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: AppColors.stageGold.withValues(alpha: 0.25)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline,
                        size: 14, color: AppColors.stageGold),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'These are polished weights (4% less than raw). Default is the full remaining amount. Editable to split batch among multiple karigars.',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.stageGold),
                      ),
                    ),
                  ],
                ),
              ),
              ..._sizeCtrl.entries.map((e) {
                final remaining =
                    _selectedBatch?.remainingSizeWeights[e.key] ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Size chip
                      Container(
                        width: 56,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.stageGold.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          e.key,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: AppColors.stageGold),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 5,
                        child: TextFormField(
                          controller: e.value,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          enabled: !isLoading,
                          onChanged: (v) {
                            _recalcJodi(e.key, v);
                            setState(() {});
                          },
                          decoration: InputDecoration(
                            labelText: 'Weight (g)',
                            suffixText: remaining > 0
                                ? 'Max ${remaining.toStringAsFixed(2)}g'
                                : null,
                            suffixStyle: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                          ),
                          validator: (v) {
                            final val = double.tryParse(v?.replaceAll(',', '.') ?? '') ?? 0;
                            if (val < 0) return 'Cannot be negative';
                            if (remaining > 0) {
                              final roundedVal = double.parse(val.toStringAsFixed(2));
                              final roundedRemaining = double.parse(remaining.toStringAsFixed(2));
                              if (roundedVal > roundedRemaining) {
                                return 'Exceeds remaining (${remaining.toStringAsFixed(2)}g)';
                              }
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _jodiCtrl[e.key],
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          enabled: !isLoading,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Jodi',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),

              // ── Summary Card ───────────────────────────────────────────
              if (totalWeight > 0) ...[
                const SizedBox(height: 4),
                _summaryCard(totalWeight, totalJodi),
                const SizedBox(height: 4),
              ],
            ] else ...[
              // No known size breakdown from batch: show manual size entry
              _sectionLabel('Weight to Give by Size (grams)'),
              const SizedBox(height: 8),
              ...kAllBangleSizes.map((size) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 56,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceVariant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(size,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.labelLarge),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 5,
                          child: TextFormField(
                            controller: _sizeCtrl.putIfAbsent(
                                size, () => TextEditingController()),
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                    decimal: true, signed: true),
                            onChanged: (val) => _recalcJodi(size, val.replaceAll(',', '.')),
                            decoration: InputDecoration(
                              labelText: 'Weight (g)',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _jodiCtrl.putIfAbsent(
                                size, () => TextEditingController()),
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true, signed: true),
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Jodi',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                              contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )),
            ],

            const SizedBox(height: 20),

            // ── Date ──────────────────────────────────────────────────────
            _sectionLabel('Date Given'),
            const SizedBox(height: 8),
            _DatePicker(
              value: _assignedDate,
              onChanged: (d) => setState(() => _assignedDate = d),
            ),

            const SizedBox(height: 20),

            // ── Notes ─────────────────────────────────────────────────────
            _textField(
              controller: _notesCtrl,
              label: 'Notes (Optional)',
              icon: Icons.notes_rounded,
              enabled: !isLoading,
              maxLines: 2,
            ),

            const SizedBox(height: 32),

            // ── Submit ─────────────────────────────────────────────────────
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: isLoading ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.stageGold,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white))
                    : const Text('Give Gold Work',
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard(double totalWeight, double totalJodi) {
    final rate = double.tryParse(_rateCtrl.text) ?? 0;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          AppColors.stageGold.withValues(alpha: 0.06),
          AppColors.stageGold.withValues(alpha: 0.12),
        ]),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.stageGold.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _sumCol('Total Weight',
              '${(totalWeight / 1000).toStringAsFixed(3)} kg'),
          _divider(),
          _sumCol('Total Jodi', totalJodi.toStringAsFixed(0)),
          _divider(),
          _sumCol('Rate', rate > 0 ? '₹${rate.toStringAsFixed(0)}/kg' : '—'),
        ],
      ),
    );
  }

  Widget _sumCol(String label, String value) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10, color: AppColors.textSecondary)),
          const SizedBox(height: 3),
          Text(value,
              style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.stageGold)),
        ],
      );

  Widget _divider() => Container(height: 30, width: 1, color: AppColors.border);

  Widget _karigarDropdown(List<WorkerModel> workers, bool disabled) {
    return DropdownButtonFormField<WorkerModel>(
      value: _selectedWorker,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon:
            const Icon(Icons.person_outline, color: AppColors.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
      ),
      hint: const Text('Select Gold Karigar'),
      items: workers
          .map((w) => DropdownMenuItem(
                value: w,
                child: Text(
                    '${w.name} (₹${w.rate % 1 == 0 ? w.rate.toStringAsFixed(0) : w.rate.toStringAsFixed(2)}/kg)'),
              ))
          .toList(),
      onChanged: disabled
          ? null
          : (w) {
              setState(() {
                _selectedWorker = w;
                if (w != null) {
                  _rateCtrl.text = w.rate % 1 == 0
                      ? w.rate.toStringAsFixed(0)
                      : w.rate.toStringAsFixed(2);
                }
              });
            },
      validator: (v) => v == null ? 'Please select a karigar' : null,
    );
  }

  Widget _batchDropdown(List<GoldBatchSummary> batches, bool disabled) {
    return DropdownButtonFormField<GoldBatchSummary>(
      value: _selectedBatch,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.workspace_premium_outlined,
            color: AppColors.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
      ),
      hint: const Text('No batch selected'),
      items: [
        const DropdownMenuItem(value: null, child: Text('None')),
        ...batches.map((b) => DropdownMenuItem(
              value: b,
              child: Text(
                  '${b.batchLabel} — ${b.designName ?? 'No design'} (${(b.totalRemainingGrams / 1000).toStringAsFixed(2)}kg left)',
                  overflow: TextOverflow.ellipsis),
            )),
      ],
      onChanged: disabled ? null : (b) => _onBatchSelected(b),
    );
  }

  Widget _sectionLabel(String label) => Text(
        label.toUpperCase(),
        style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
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
    List<TextInputFormatter>? inputFormatters,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboard,
      validator: validator,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        helperMaxLines: 2,
        prefixIcon: Icon(icon, color: AppColors.textSecondary, size: 20),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide:
                const BorderSide(color: AppColors.stageGold, width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

// ─── Inline date picker ────────────────────────────────────────────────────────

class _DatePicker extends StatelessWidget {
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  const _DatePicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 1)),
        );
        if (picked != null) onChanged(picked);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined,
                size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 12),
            Text(
              DateFormat('dd MMMM yyyy').format(value),
              style: AppTextStyles.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
