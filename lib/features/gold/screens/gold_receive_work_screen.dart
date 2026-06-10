import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/worker_model.dart';
import '../../../shared/models/design_model.dart';
import '../../../features/inventory/repositories/designs_repository.dart';
import '../models/gold_models.dart';
import '../providers/gold_providers.dart';
import '../utils/gold_calculations.dart';

class GoldReceiveWorkScreen extends ConsumerStatefulWidget {
  const GoldReceiveWorkScreen({super.key});

  @override
  ConsumerState<GoldReceiveWorkScreen> createState() =>
      _GoldReceiveWorkScreenState();
}

class _GoldReceiveWorkScreenState
    extends ConsumerState<GoldReceiveWorkScreen> {
  final _formKey = GlobalKey<FormState>();

  // ── Selections ─────────────────────────────────────────────────────────────
  WorkerModel?             _selectedWorker;
  GoldTransactionModel?    _selectedAssignment;
  DesignModel?             _designModel;
  DateTime                 _receiveDate = DateTime.now();
  /// The stage this batch should go to after Gold.
  String _nextStage = 'mena'; // default: Mena

  // ── Controllers ────────────────────────────────────────────────────────────
  final _receivedWtCtrl    = TextEditingController();
  final _rateCtrl          = TextEditingController();
  final _notesCtrl         = TextEditingController();
  final _rejWtOverrideCtrl = TextEditingController();

  // Per-size rejection controllers
  final Map<String, TextEditingController> _rejJodiCtrl    = {};
  final Map<String, TextEditingController> _rejBanglesCtrl = {};

  // ── Computed ───────────────────────────────────────────────────────────────
  Map<String, double> _sizeRejectionWeights = {};

  @override
  void dispose() {
    _receivedWtCtrl.dispose();
    _rateCtrl.dispose();
    _notesCtrl.dispose();
    _rejWtOverrideCtrl.dispose();
    for (final c in _rejJodiCtrl.values) c.dispose();
    for (final c in _rejBanglesCtrl.values) c.dispose();
    super.dispose();
  }

  // ─── When assignment selected ──────────────────────────────────────────────
  Future<void> _onAssignmentSelected(GoldTransactionModel? tx) async {
    for (final c in _rejJodiCtrl.values) c.dispose();
    for (final c in _rejBanglesCtrl.values) c.dispose();
    _rejJodiCtrl.clear();
    _rejBanglesCtrl.clear();

    setState(() {
      _selectedAssignment   = tx;
      _designModel          = null;
      _sizeRejectionWeights = {};
      _rejWtOverrideCtrl.clear();
      if (tx != null) {
        final rate = tx.rate;
        _rateCtrl.text = rate % 1 == 0
            ? rate.toStringAsFixed(0)
            : rate.toStringAsFixed(2);
        // Default received weight: given weight * 1.09 (gold weight gain)
        final defaultRcv = tx.weightGiven * kGoldWeightGainFactor;
        _receivedWtCtrl.text = defaultRcv.toStringAsFixed(2);
        // Auto-calc rejection from default received weight
        _recalcRejectionFromWeight(defaultRcv, tx.weightGiven * kGoldWeightGainFactor);
        // Build rejection controllers for each size
        for (final size in tx.sizeWeightsGiven.keys) {
          _rejJodiCtrl[size]    = TextEditingController(text: '0');
          _rejBanglesCtrl[size] = TextEditingController(text: '0');
        }
      }
    });

    if (tx?.designId != null) {
      try {
        final repo = ref.read(designsRepositoryProvider);
        final designs = await repo.getCachedDesigns();
        final d = designs.firstWhere((d) => d.id == tx!.designId,
            orElse: () => designs.first);
        if (mounted) {
          setState(() {
            _designModel = d.id == tx!.designId ? d : null;
            _recalcRejection();
          });
        }
      } catch (_) {}
    }
  }

  // ─── Auto-calculate rejection weight from received weight ────────────────
  /// Rejection = expected - actual (clamped to >= 0). Editable by user.
  void _recalcRejectionFromWeight(double receivedGrams, double expectedGrams) {
    final diff = (expectedGrams - receivedGrams).clamp(0.0, double.infinity);
    _rejWtOverrideCtrl.text = diff.toStringAsFixed(2);
  }

  // ─── Rejection weight recalculation (piece-wise) ───────────────────────
  void _recalcRejection() {
    final tx = _selectedAssignment;
    if (tx == null) return;

    // Total jodi given from the assignment
    final totalJodi = tx.setsGiven;
    // Total weight given (grams)
    final totalWeightG = tx.weightGiven;
    final wtPerJodi = totalJodi > 0 ? totalWeightG / totalJodi : 0.0;

    final result = <String, double>{};
    for (final size in _rejJodiCtrl.keys) {
      final jodiCount    = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      final bangles      = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      final piecesPerSet = _designModel?.setSize ?? 2;
      
      if (_designModel != null) {
        final totalPieces  = (jodiCount * piecesPerSet) + bangles;
        final rawUnitWt    = _designModel!.weightForSize(size);
        final pieceWt      = piecesPerSet > 0 ? (rawUnitWt / piecesPerSet) : 0.0;
        final goldedWt     = pieceWt * 0.96 * 1.09;
        result[size]       = totalPieces * goldedWt;
      } else {
        // Fallback: 2 bangles ≈ 1 jodi
        final effectiveJodi = jodiCount + (bangles / 2.0);
        // rejection weight proportional to jodi count
        result[size] = effectiveJodi * wtPerJodi;
      }
    }

    setState(() {
      _sizeRejectionWeights = result;
      final autoTotal =
          result.values.fold<double>(0, (a, b) => a + b);
      _rejWtOverrideCtrl.text = autoTotal.toStringAsFixed(2);
    });
  }

  double get _effectiveRejectionGrams {
    final override = double.tryParse(_rejWtOverrideCtrl.text);
    if (override != null) return override;
    return _sizeRejectionWeights.values.fold(0, (a, b) => a + b);
  }

  int get _totalRejectionBangles {
    int total = 0;
    for (final size in _rejJodiCtrl.keys) {
      final jodi    = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      final bangles = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      final piecesPerSet = _designModel?.setSize ?? 2;
      total += (jodi * piecesPerSet) + bangles;
    }
    return total;
  }

  Map<String, int> get _rejectionJodiMap {
    final map = <String, int>{};
    for (final size in _rejJodiCtrl.keys) {
      final v = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      if (v > 0) map[size] = v;
    }
    return map;
  }

  Map<String, int> get _rejectionBanglesMap {
    final map = <String, int>{};
    for (final size in _rejBanglesCtrl.keys) {
      final v = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      if (v > 0) map[size] = v;
    }
    return map;
  }

  // ─── Submit ────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWorker == null || _selectedAssignment == null) {
      _snack('Please select karigar and assignment', isError: true);
      return;
    }

    final tx     = _selectedAssignment!;
    final rcvWt  = double.tryParse(_receivedWtCtrl.text) ?? 0;
    final rate   = double.tryParse(_rateCtrl.text) ?? tx.rate;
    final amount = goldAmountPayable(receivedWeightGrams: rcvWt, ratePerKg: rate);
    final profile = ref.read(currentProfileProvider);

    final ok = await ref.read(goldReceiveWorkProvider.notifier).receiveWork(
          giveTxId:            tx.id,
          workerId:            tx.workerId,
          receivedWeightGrams: rcvWt,
          rejectionBangles:    _totalRejectionBangles,
          rejectionWeightGrams: _effectiveRejectionGrams,
          sizeRejectionJodi:   _rejectionJodiMap,
          sizeRejectionBangles: _rejectionBanglesMap,
          rate:                rate,
          amountPayable:       amount,
          receiveDate:         _receiveDate,
          notes:               _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          userId:              profile?.id ?? '',
          targetStage:         _nextStage,
        );

    if (!mounted) return;

    if (ok) {
      _snack(
          'Work received! ✓  ₹${amount.toStringAsFixed(0)} payable for ${(rcvWt / 1000).toStringAsFixed(3)} kg');
      context.pop();
    } else {
      final err = ref.read(goldReceiveWorkProvider).error;
      _snack('Error: $err', isError: true);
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
    final workersAsync  = ref.watch(goldWorkersProvider);
    final receiveState  = ref.watch(goldReceiveWorkProvider);
    final isLoading     = receiveState.isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Receive Gold Work',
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
            // ── Step 1: Karigar ────────────────────────────────────────────
            _step('1', 'Select Karigar'),
            const SizedBox(height: 10),
            workersAsync.when(
              data: (workers) => _karigarDropdown(workers, isLoading),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error: $e'),
            ),

            const SizedBox(height: 20),

            // ── Step 2: Assignment ─────────────────────────────────────────
            if (_selectedWorker != null) ...[
              _step('2', 'Select Assignment'),
              const SizedBox(height: 10),
              Consumer(builder: (ctx, r, _) {
                final assignAsync = r.watch(
                    goldActiveAssignmentsForWorkerProvider(_selectedWorker!.id));
                return assignAsync.when(
                  data: (list) => _assignmentDropdown(list, isLoading),
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error: $e'),
                );
              }),
            ],

            // ── Assignment Info Card ───────────────────────────────────────
            if (_selectedAssignment != null) ...[
              const SizedBox(height: 16),
              _assignmentInfoCard(_selectedAssignment!),
            ],

            // ── Step 3: Receive Details ────────────────────────────────────
            if (_selectedAssignment != null) ...[
              const SizedBox(height: 20),
              _step('3', 'Receive Details'),
              const SizedBox(height: 10),

              // Received weight
              _textField(
                controller: _receivedWtCtrl,
                label: 'Weight Received (grams)',
                icon: Icons.scale_outlined,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                enabled: !isLoading,
                onChanged: (v) {
                  final rcv = double.tryParse(v) ?? 0;
                  final expected = (_selectedAssignment?.weightGiven ?? 0) * kGoldWeightGainFactor;
                  _recalcRejectionFromWeight(rcv, expected);
                  setState(() {});
                },
                validator: (v) {
                  final val = double.tryParse(v ?? '') ?? 0;
                  if (val <= 0) return 'Enter a valid weight';
                  final given = _selectedAssignment?.weightGiven ?? 0;
                  if (val > given * 1.20)
                    return 'Cannot exceed given weight + 20%';
                  return null;
                },
                helperText:
                    'Expected: ${((_selectedAssignment?.weightGiven ?? 0) * kGoldWeightGainFactor).toStringAsFixed(2)}g (+9% gold weight gain)',
              ),
              const SizedBox(height: 14),

              // Rate per kg
              _textField(
                controller: _rateCtrl,
                label: 'Rate per Kg (₹)',
                icon: Icons.currency_rupee_rounded,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                enabled: !isLoading,
                validator: (v) =>
                    (double.tryParse(v ?? '') == null) ? 'Enter a valid rate' : null,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 20),

              // ── Step 4: Rejection ─────────────────────────────────────
              _step('4', 'Rejection Entry'),
              const SizedBox(height: 8),
              if (_designModel == null)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 16, color: AppColors.warning),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Design weights not loaded – falling back to proportional weight calculation. Link a design to the batch for accurate size-wise calculation.',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
              ..._buildRejectionInputs(isLoading),

              // Rejection summary
              if (_sizeRejectionWeights.isNotEmpty &&
                  _sizeRejectionWeights.values.any((v) => v > 0)) ...[
                const SizedBox(height: 12),
                _rejectionSummaryCard(),
              ],

              // Editable net rejection weight
              const SizedBox(height: 12),
              _textField(
                controller: _rejWtOverrideCtrl,
                label: 'Net Rejection Weight (g)',
                icon: Icons.monitor_weight_outlined,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                enabled: !isLoading,
                helperText: 'Auto-calculated; edit to override. This goes to scrap.',
              ),

              // ── Calc Preview ──────────────────────────────────────────
              const SizedBox(height: 16),
              _calcPreviewCard(),

              const SizedBox(height: 14),

              // ── Step 5: Next Stage ────────────────────────────────────────
              const SizedBox(height: 20),
              _step('5', 'Next Stage'),
              const SizedBox(height: 8),
              _NextStagePicker(
                availableStages: const [
                  ('mena',      'Mena (Enamel)', Icons.format_paint_rounded),
                  ('packaging', 'Packaging',     Icons.local_shipping_rounded),
                ],
                selected: _nextStage,
                onChanged: (v) => setState(() => _nextStage = v),
              ),

              // Date
              const SizedBox(height: 14),
              _sectionLabel('Date Received'),
              const SizedBox(height: 8),
              _DatePicker(
                value: _receiveDate,
                onChanged: (d) => setState(() => _receiveDate = d),
              ),

              const SizedBox(height: 14),

              // Notes
              _textField(
                controller: _notesCtrl,
                label: 'Notes (Optional)',
                icon: Icons.notes_rounded,
                enabled: !isLoading,
                maxLines: 2,
              ),

              const SizedBox(height: 32),

              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: isLoading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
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
                      : const Text('Confirm Receipt',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold)),
                ),
              ),
            ],
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ─── Rejection inputs per size ───────────────────────────────────────────────
  List<Widget> _buildRejectionInputs(bool isLoading) {
    if (_rejJodiCtrl.isEmpty) return [];
    return _rejJodiCtrl.keys.map((size) {
      final sizeUnitWt  = _designModel?.weightForSize(size) ?? 0;
      final piecesPerSet = _designModel?.setSize ?? 2;
      final rejWt       = _sizeRejectionWeights[size] ?? 0;
      final jodi        = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      final bangles     = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      final totalPieces = (jodi * piecesPerSet) + bangles;
      final pieceWt     = piecesPerSet > 0 ? (sizeUnitWt / piecesPerSet) : 0.0;
      final goldedPieceWt = pieceWt * 0.96 * 1.09;

      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.stageGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(size,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.stageGold)),
                ),
                const Spacer(),
                if (sizeUnitWt > 0)
                  Text(
                    '${sizeUnitWt.toStringAsFixed(2)}g/bangle',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Rejection Jodi',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _rejJodiCtrl[size]!,
                        enabled: !isLoading,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        onChanged: (_) => _recalcRejection(),
                        decoration: InputDecoration(
                          hintText: '0',
                          suffixText: 'jodi',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Single Bangles',
                          style: AppTextStyles.labelSmall
                              .copyWith(color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      TextFormField(
                        controller: _rejBanglesCtrl[size]!,
                        enabled: !isLoading,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        onChanged: (_) => _recalcRejection(),
                        decoration: InputDecoration(
                          hintText: '0',
                          suffixText: 'pcs',
                          isDense: true,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (rejWt > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.calculate_outlined,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  if (_designModel != null)
                    Text(
                      '$totalPieces pcs × ${goldedPieceWt.toStringAsFixed(2)}g = ',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                  Text(
                    'Rejection weight: ${rejWt.toStringAsFixed(2)}g',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.error),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }).toList();
  }

  Widget _rejectionSummaryCard() {
    final total =
        _sizeRejectionWeights.values.fold<double>(0, (a, b) => a + b);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rejection Summary',
              style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.error, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...(_sizeRejectionWeights.entries
              .where((e) => e.value > 0)
              .map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        _tag(e.key),
                        const Spacer(),
                        Text('${e.value.toStringAsFixed(2)}g',
                            style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ))),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total Rejection Weight',
                  style: AppTextStyles.bodySmall
                      .copyWith(fontWeight: FontWeight.bold)),
              Text('${total.toStringAsFixed(2)}g',
                  style: AppTextStyles.titleMedium
                      .copyWith(color: AppColors.error)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '⚠ This weight will be moved to scrap in the metal stage.',
            style: AppTextStyles.labelSmall.copyWith(color: AppColors.warning),
          ),
        ],
      ),
    );
  }

  Widget _calcPreviewCard() {
    final rate   = double.tryParse(_rateCtrl.text) ?? 0;
    final rcvWt  = double.tryParse(_receivedWtCtrl.text) ?? 0;
    final amount = goldAmountPayable(receivedWeightGrams: rcvWt, ratePerKg: rate);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.success.withValues(alpha: 0.08),
            AppColors.stageGold.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Calculation Preview',
              style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.success, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _calcCol(
                  'Received',
                  '${(rcvWt / 1000).toStringAsFixed(3)} kg',
                  AppColors.stageGold),
              _vd(),
              _calcCol('Rate', '₹${rate.toStringAsFixed(0)}/kg',
                  AppColors.textSecondary),
              _vd(),
              _calcCol('Payable', '₹${amount.toStringAsFixed(0)}',
                  AppColors.primary, big: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _calcCol(String label, String value, Color color, {bool big = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 10, color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        Text(value,
            style: TextStyle(
                fontSize: big ? 18 : 14,
                fontWeight: FontWeight.bold,
                color: color)),
      ],
    );
  }

  Widget _vd() =>
      Container(height: 36, width: 1, color: AppColors.border);

  Widget _tag(String label) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.stageGold.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: const TextStyle(
                fontSize: 11,
                color: AppColors.stageGold,
                fontWeight: FontWeight.w600)),
      );

  Widget _assignmentInfoCard(GoldTransactionModel tx) {
    final dateStr = DateFormat('dd MMM yyyy').format(tx.assignedDate);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.stageGold.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.stageGold.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Assignment Details',
              style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.stageGold, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _infoRow('Batch ID', '#GLD-${tx.id.substring(0, 6).toUpperCase()}'),
          if (tx.designName != null)
            _infoRow('Design', '${tx.designNumber ?? ''} — ${tx.designName}'),
          _infoRow('Given Date', dateStr),
          _infoRow('Given Weight',
              '${(tx.weightGiven / 1000).toStringAsFixed(3)} kg'),
          _infoRow('Expected Received',
              '${(tx.expectedReceivedWeight / 1000).toStringAsFixed(3)} kg (+9%)'),
          if (tx.sizeWeightsGiven.isNotEmpty) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: tx.sizeWeightsGiven.entries
                  .map((e) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                            '${e.key}: ${(e.value / 1000).toStringAsFixed(2)}kg',
                            style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.stageGold,
                                fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 130,
              child: Text(label,
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary)),
            ),
            Expanded(
              child: Text(value,
                  style: AppTextStyles.bodySmall
                      .copyWith(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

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
        filled: true,
        fillColor: Colors.white,
      ),
      hint: const Text('Select Gold Karigar'),
      items: workers
          .map((w) => DropdownMenuItem(
                value: w,
                child: Text(w.name),
              ))
          .toList(),
      onChanged: disabled
          ? null
          : (w) => setState(() {
                _selectedWorker = w;
                _selectedAssignment = null;
                _receivedWtCtrl.clear();
                _rateCtrl.clear();
              }),
      validator: (v) => v == null ? 'Please select a karigar' : null,
    );
  }

  Widget _assignmentDropdown(
      List<GoldTransactionModel> list, bool disabled) {
    if (list.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: AppColors.warningLight,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.warning.withValues(alpha: 0.3))),
        child: const Text(
            'No active gold assignments for this karigar.',
            style: TextStyle(color: AppColors.warning)),
      );
    }
    return DropdownButtonFormField<GoldTransactionModel>(
      value: _selectedAssignment,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.workspace_premium_outlined,
            color: AppColors.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
        filled: true,
        fillColor: Colors.white,
      ),
      hint: const Text('Select Assignment'),
      items: list
          .map((tx) => DropdownMenuItem(
                value: tx,
                child: Text(
                    '#GLD-${tx.id.substring(0, 6).toUpperCase()} — ${(tx.weightGiven / 1000).toStringAsFixed(2)}kg',
                    overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged:
          disabled ? null : (tx) => _onAssignmentSelected(tx),
      validator: (v) => v == null ? 'Please select an assignment' : null,
    );
  }

  Widget _step(String num, String label) {
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: AppColors.stageGold,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(num,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13)),
          ),
        ),
        const SizedBox(width: 10),
        Text(label,
            style: AppTextStyles.titleMedium
                .copyWith(fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _sectionLabel(String label) => Text(
        label,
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
    ValueChanged<String>? onChanged,
    String? helperText,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboard,
      validator: validator,
      onChanged: onChanged,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        helperMaxLines: 3,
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

// ─── Date Picker ─────────────────────────────────────────────────────────────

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

// ─── Next Stage Picker ────────────────────────────────────────────────────────

class _NextStagePicker extends StatelessWidget {
  final List<(String, String, IconData)> availableStages;
  final String selected;
  final ValueChanged<String> onChanged;

  const _NextStagePicker({
    required this.availableStages,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Where should this batch go next?',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          Row(
            children: availableStages.map((s) {
              final (key, label, icon) = s;
              final isSelected = selected == key;
              final color = _colorForStage(key);
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GestureDetector(
                    onTap: () => onChanged(key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? color.withValues(alpha: 0.12)
                            : AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected ? color : AppColors.border,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon,
                              size: 22,
                              color: isSelected
                                  ? color
                                  : AppColors.textSecondary),
                          const SizedBox(height: 6),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? color
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Color _colorForStage(String key) {
    switch (key) {
      case 'mena':      return AppColors.stageMena;
      case 'packaging': return AppColors.stagePackaging;
      default:          return AppColors.primary;
    }
  }
}
