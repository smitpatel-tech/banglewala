import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/design_model.dart';
import '../../../shared/models/worker_model.dart';
import '../../../features/inventory/repositories/designs_repository.dart';
import '../models/polish_models.dart';
import '../providers/polish_providers.dart';
import '../utils/polish_calculations.dart';

class PolishReceiveWorkScreen extends ConsumerStatefulWidget {
  const PolishReceiveWorkScreen({super.key});

  @override
  ConsumerState<PolishReceiveWorkScreen> createState() =>
      _PolishReceiveWorkScreenState();
}

class _PolishReceiveWorkScreenState
    extends ConsumerState<PolishReceiveWorkScreen> {
  final _formKey = GlobalKey<FormState>();

  // ── Selections ─────────────────────────────────────────────────────────────
  WorkerModel?             _selectedWorker;
  PolishTransactionModel?  _selectedAssignment;
  DesignModel?             _designModel;
  DateTime                 _receiveDate = DateTime.now();
  /// The stage this batch should be sent to after Polish.
  String _nextStage = 'gold'; // default: Gold

  // ── Controllers ────────────────────────────────────────────────────────────
  final _receivedWtCtrl     = TextEditingController();
  final _rateCtrl           = TextEditingController();
  final _notesCtrl          = TextEditingController();
  final _rejWtOverrideCtrl  = TextEditingController(); // editable rejection weight
  final _payableSetsCtrl    = TextEditingController(); // editable payable sets

  // Per-size rejection controllers: size -> {jodiCtrl, banglesCtrl}
  final Map<String, TextEditingController> _rejJodiCtrl    = {};
  final Map<String, TextEditingController> _rejBanglesCtrl = {};

  // ── Computed ───────────────────────────────────────────────────────────────
  /// Per-size rejection weight in grams (calculated)
  Map<String, double> _sizeRejectionWeights = {};

  // Pieces per set from the design (default 2)
  int get _piecesPerSet => _designModel?.setSize ?? 2;

  @override
  void dispose() {
    _receivedWtCtrl.dispose();
    _rateCtrl.dispose();
    _notesCtrl.dispose();
    _rejWtOverrideCtrl.dispose();
    _payableSetsCtrl.dispose();
    for (final c in _rejJodiCtrl.values) c.dispose();
    for (final c in _rejBanglesCtrl.values) c.dispose();
    super.dispose();
  }

  // ── When an assignment is selected ─────────────────────────────────────────
  Future<void> _onAssignmentSelected(PolishTransactionModel? tx) async {
    // Reset rejection controllers for old sizes
    for (final c in _rejJodiCtrl.values) c.dispose();
    for (final c in _rejBanglesCtrl.values) c.dispose();
    _rejJodiCtrl.clear();
    _rejBanglesCtrl.clear();

    setState(() {
      _selectedAssignment   = tx;
      _designModel          = null;
      _sizeRejectionWeights = {};
      _rejWtOverrideCtrl.clear();
      _payableSetsCtrl.clear();
      if (tx != null) {
        final rate = tx.rate;
        _rateCtrl.text = rate % 1 == 0 ? rate.toStringAsFixed(0) : rate.toStringAsFixed(2);
        final defaultRcv = defaultReceivedWeight(tx.weightGiven);
        _receivedWtCtrl.text = defaultRcv.toStringAsFixed(2);
        // Build rejection controllers for each size
        for (final size in tx.sizeWeightsGiven.keys) {
          _rejJodiCtrl[size]    = TextEditingController(text: '0');
          _rejBanglesCtrl[size] = TextEditingController(text: '0');
        }
        // Auto-fill payable sets from sizeJodiGiven
        final totalJodi = tx.sizeJodiGiven.values.fold<double>(0.0, (a, b) => a + b);
        _payableSetsCtrl.text = totalJodi > 0 ? totalJodi.toStringAsFixed(2) : '';
      }
    });

    // Load design for per-size weights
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

  // ── Recalculate rejection weights ──────────────────────────────────────────
  void _recalcRejection() {
    final tx = _selectedAssignment;
    if (tx == null) return;

    final result = <String, double>{};
    for (final size in _rejJodiCtrl.keys) {
      final jodiCount    = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      final bangles      = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      // 1 Jodi = _piecesPerSet pieces
      final totalPieces  = (jodiCount * _piecesPerSet) + bangles;
      // unitWt is weight of a Jodi; pieceWt = unitWt / piecesPerSet, then -4% for polish
      final rawUnitWt    = _designModel?.weightForSize(size) ?? 0.0;
      final pieceWt      = _piecesPerSet > 0 ? (rawUnitWt / _piecesPerSet) : 0.0;
      final polishedWt   = pieceWt * 0.96;
      result[size]       = totalPieces * polishedWt;
    }
    setState(() {
      _sizeRejectionWeights = result;
      // Auto-update override only if user hasn't manually edited it
      final autoTotal = result.values.fold<double>(0, (a, b) => a + b);
      _rejWtOverrideCtrl.text = autoTotal.toStringAsFixed(2);
    });
  }

  // ── Total rejection weight (uses override if user edited it) ──────────────
  double get _effectiveRejectionGrams {
    final override = double.tryParse(_rejWtOverrideCtrl.text);
    if (override != null) return override;
    return _totalRejectionGrams;
  }

  double get _totalRejectionGrams =>
      _sizeRejectionWeights.values.fold(0, (a, b) => a + b);

  // ── Total rejection bangles (uses piecesPerSet) ────────────────────────────
  int get _totalRejectionBangles {
    int total = 0;
    for (final size in _rejJodiCtrl.keys) {
      final jodi    = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      final bangles = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      total += (jodi * _piecesPerSet) + bangles;
    }
    return total;
  }

  // ── Payable sets (use editable field, auto-filled from sizeJodiGiven) ─────
  double get _payableSets {
    return double.tryParse(_payableSetsCtrl.text) ?? 0;
  }

  // ── Build rejection jodi map ───────────────────────────────────────────────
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

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWorker == null || _selectedAssignment == null) {
      _snack('Please select karigar and assignment', isError: true);
      return;
    }

    final tx      = _selectedAssignment!;
    final rcvWt   = double.tryParse(_receivedWtCtrl.text) ?? 0;
    final rate    = double.tryParse(_rateCtrl.text) ?? tx.rate;
    final profile = ref.read(currentProfileProvider);

    final sets   = _payableSets;
    final amount = sets * rate;

    final ok = await ref.read(polishReceiveWorkProvider.notifier).receiveWork(
          giveTxId:            tx.id,
          workerId:            tx.workerId,
          receivedWeightGrams: rcvWt,
          setsReceived:        sets,
          rejectionBangles:    _totalRejectionBangles,
          rejectionWeightGrams: _effectiveRejectionGrams,
          sizeRejectionJodi:   _rejectionJodiMap,
          sizeRejectionBangles: _rejectionBanglesMap,
          rate:                rate,
          amountPayable:       amount,
          receiveDate:         _receiveDate,
          notes:               _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          userId:              profile?.id ?? '',
        );

    if (!mounted) return;

    if (ok) {
      _snack('Work received! ✓  ₹${amount.toStringAsFixed(0)} payable for ${sets.toStringAsFixed(2)} sets');
      context.pop();
    } else {
      final err = ref.read(polishReceiveWorkProvider).error;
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
    final workersAsync = ref.watch(polishWorkersProvider);
    final receiveState = ref.watch(polishReceiveWorkProvider);
    final isLoading    = receiveState.isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Receive Polish Work',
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
            // ── Step 1: Select Karigar ─────────────────────────────────────
            _step('1', 'Select Karigar'),
            const SizedBox(height: 10),
            workersAsync.when(
              data: (workers) => _karigarDropdown(workers, isLoading),
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Error: $e'),
            ),

            const SizedBox(height: 20),

            // ── Step 2: Select Active Assignment ──────────────────────────
            if (_selectedWorker != null) ...[
              _step('2', 'Select Assignment'),
              const SizedBox(height: 10),
              Consumer(builder: (ctx, r, _) {
                final assignAsync = r.watch(
                    activeAssignmentsForWorkerProvider(_selectedWorker!.id));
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

            // ── Step 3: Receive Details ───────────────────────────────────
            if (_selectedAssignment != null) ...[
              const SizedBox(height: 20),
              _step('3', 'Receive Details'),
              const SizedBox(height: 10),

              // Received weight
              _textField(
                controller: _receivedWtCtrl,
                label: 'Weight Received (grams)',
                icon: Icons.scale_outlined,
                keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true),
                enabled: !isLoading,
                validator: (v) {
                  final val = double.tryParse(v?.replaceAll(',', '.') ?? '') ?? 0;
                  if (val <= 0) return 'Enter a valid weight';
                  final given = _selectedAssignment?.weightGiven ?? 0;
                  if (val > given * 1.05) return 'Cannot exceed given weight + 5%';
                  return null;
                },
                helperText:
                    'Expected: ${(defaultReceivedWeight(_selectedAssignment?.weightGiven ?? 0)).toStringAsFixed(2)}g (4% polish loss)',
              ),
              const SizedBox(height: 14),

              // Rate
              _textField(
                controller: _rateCtrl,
                label: 'Rate per Set (₹)',
                icon: Icons.currency_rupee_rounded,
                keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true),
                enabled: !isLoading,
                validator: (v) =>
                    (double.tryParse(v?.replaceAll(',', '.') ?? '') == null) ? 'Enter a valid rate' : null,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 20),

              // ── Step 4: Rejection per Size ──────────────────────────────
              _step('4', 'Rejection Entry'),
              const SizedBox(height: 6),
              if (_designModel == null)
                Container(
                  padding: const EdgeInsets.all(12),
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
                          'Design weights not loaded – rejection weight will be 0g. Link a design to the batch for auto-calculation.',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.warning),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              ..._buildRejectionInputs(isLoading),

              // ── Rejection Summary ─────────────────────────────────────────
              if (_sizeRejectionWeights.isNotEmpty) ...[
                const SizedBox(height: 12),
                _rejectionSummaryCard(),
              ],

              // ── Editable Net Rejection Weight ─────────────────────────────
              const SizedBox(height: 12),
              _textField(
                controller: _rejWtOverrideCtrl,
                label: 'Net Rejection Weight (g)',
                icon: Icons.monitor_weight_outlined,
                keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true),
                enabled: !isLoading,
                helperText: 'Auto-calculated; edit to override',
              ),

              const SizedBox(height: 12),

              // ── Editable Payable Sets ─────────────────────────────────────
              _sectionLabel('Payable Sets'),
              const SizedBox(height: 8),
              TextFormField(
                controller: _payableSetsCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                enabled: !isLoading,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Payable Jodi / Sets',
                  helperText: 'Auto-filled from given Jodi; edit to override',
                  prefixIcon: const Icon(Icons.grid_view_rounded,
                      color: AppColors.textSecondary, size: 20),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.stagePolish, width: 2)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                ),
                validator: (v) {
                  if (double.tryParse(v ?? '') == null) return 'Enter a valid number';
                  return null;
                },
              ),

              // ── Calc Preview ──────────────────────────────────────────────
              _calcPreviewCard(),

              const SizedBox(height: 14),

              // ── Step 5: Next Stage ────────────────────────────────────────
              const SizedBox(height: 20),
              _step('5', 'Next Stage'),
              const SizedBox(height: 8),
              _NextStagePicker(
                availableStages: const [
                  ('gold',      'Gold Plating',  Icons.workspace_premium_rounded),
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
                              strokeWidth: 2.5, color: Colors.white))
                      : const Text('Confirm Receipt',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  // ─── Rejection inputs per size ──────────────────────────────────────────────
  List<Widget> _buildRejectionInputs(bool isLoading) {
    if (_rejJodiCtrl.isEmpty) return [];
    return _rejJodiCtrl.keys.map((size) {
      final sizeUnitWt  = _designModel?.weightForSize(size) ?? 0;
      final rejWt       = _sizeRejectionWeights[size] ?? 0;
      final jodi        = int.tryParse(_rejJodiCtrl[size]!.text) ?? 0;
      final bangles     = int.tryParse(_rejBanglesCtrl[size]!.text) ?? 0;
      final totalPieces = (jodi * _piecesPerSet) + bangles;
      final pieceWt     = _piecesPerSet > 0 ? (sizeUnitWt / _piecesPerSet) : 0.0;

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
                    color: AppColors.stagePolish.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(size,
                      style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.stagePolish)),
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
            if (totalPieces > 0) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.calculate_outlined,
                      size: 14, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Text(
                    '$totalPieces pieces × ${(pieceWt * 0.96).toStringAsFixed(2)}g (−4%) = ',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary),
                  ),
                  Text(
                    '${rejWt.toStringAsFixed(2)}g',
                    style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.error, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }).toList();
  }

  // ─── Rejection summary ──────────────────────────────────────────────────────
  Widget _rejectionSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: AppColors.error.withValues(alpha: 0.25)),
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
                        Text(
                          '${e.value.toStringAsFixed(2)}g',
                          style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600),
                        ),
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
              Text(
                '${_totalRejectionGrams.toStringAsFixed(2)}g',
                style: AppTextStyles.titleMedium
                    .copyWith(color: AppColors.error),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '⚠ This weight will be credited back to the raw karigar.',
            style: AppTextStyles.labelSmall
                .copyWith(color: AppColors.warning),
          ),
        ],
      ),
    );
  }

  // ─── Calc preview ───────────────────────────────────────────────────────────
  Widget _calcPreviewCard() {
    final rate   = double.tryParse(_rateCtrl.text) ?? 0;
    final sets   = _payableSets;
    final amount = sets * rate;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.success.withValues(alpha: 0.08),
            AppColors.primaryContainer,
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
              _calcCol('Rejection Pieces', '$_totalRejectionBangles',
                  AppColors.error),
              _divider(),
              _calcCol('Payable Sets', sets.toStringAsFixed(2),
                  AppColors.stagePolish, big: true),
              _divider(),
              _calcCol('Amount', '₹${amount.toStringAsFixed(0)}',
                  AppColors.primary, big: true),
            ],
          ),
          if (_designModel == null) ...[
            const SizedBox(height: 8),
            const Text(
              '⚠ Set count is 0 because design weights not loaded.',
              style: TextStyle(fontSize: 11, color: AppColors.warning),
            ),
          ],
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

  Widget _divider() =>
      Container(height: 36, width: 1, color: AppColors.border);

  Widget _tag(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.stagePolish.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11,
                color: AppColors.stagePolish,
                fontWeight: FontWeight.w600)),
      );

  // ─── Assignment info card ───────────────────────────────────────────────────
  Widget _assignmentInfoCard(PolishTransactionModel tx) {
    final dateStr = DateFormat('dd MMM yyyy').format(tx.assignedDate);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.stagePolish.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.stagePolish.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Assignment Details',
              style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.stagePolish,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _infoRow('Batch ID', '#PLH-${tx.id.substring(0, 6).toUpperCase()}'),
          if (tx.designName != null)
            _infoRow('Design', '${tx.designNumber ?? ''} — ${tx.designName}'),
          _infoRow('Given Date', dateStr),
          _infoRow('Given Weight',
              '${(tx.weightGiven / 1000).toStringAsFixed(3)} kg'),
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
                                color: AppColors.stagePolish,
                                fontWeight: FontWeight.w600)),
                      ))
                  .toList(),
            ),
          ],
          if (_designModel != null) ...[
            const SizedBox(height: 6),
            Text(
              'Set Size: ${_piecesPerSet} pcs/set',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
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
                width: 110,
                child: Text(label,
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary))),
            Expanded(
                child: Text(value,
                    style: AppTextStyles.bodySmall
                        .copyWith(fontWeight: FontWeight.w600))),
          ],
        ),
      );

  // ─── Dropdowns ─────────────────────────────────────────────────────────────
  Widget _karigarDropdown(List<WorkerModel> workers, bool disabled) {
    return DropdownButtonFormField<WorkerModel>(
      value: _selectedWorker,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.person_outline,
            color: AppColors.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
      ),
      hint: const Text('Select Polish Karigar'),
      items: workers
          .map((w) => DropdownMenuItem(
                value: w,
                child: Text(w.name),
              ))
          .toList(),
      onChanged: disabled
          ? null
          : (w) => setState(() {
                _selectedWorker     = w;
                _selectedAssignment = null;
                _sizeRejectionWeights = {};
              }),
      validator: (v) => v == null ? 'Please select a karigar' : null,
    );
  }

  Widget _assignmentDropdown(
      List<PolishTransactionModel> assignments, bool disabled) {
    if (assignments.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: const Text(
          'No active assignments for this karigar.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }

    return DropdownButtonFormField<PolishTransactionModel>(
      value: _selectedAssignment,
      isExpanded: true,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.list_alt_rounded,
            color: AppColors.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border)),
      ),
      hint: const Text('Select Assignment'),
      items: assignments.map((a) {
        final dateStr = DateFormat('dd MMM').format(a.assignedDate);
        final wt = (a.weightGiven / 1000).toStringAsFixed(2);
        return DropdownMenuItem(
          value: a,
          child: Text(
              '#${a.id.substring(0, 6).toUpperCase()} — $dateStr — ${wt}kg',
              overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: disabled ? null : (a) => _onAssignmentSelected(a),
      validator: (v) => v == null ? 'Please select an assignment' : null,
    );
  }

  // ─── Helper widgets ─────────────────────────────────────────────────────────
  Widget _step(String number, String label) {
    return Row(children: [
      Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: AppColors.stagePolish,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(number,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12)),
        ),
      ),
      const SizedBox(width: 8),
      Text(label.toUpperCase(),
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
              letterSpacing: 0.8)),
    ]);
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
    void Function(String)? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboard,
      validator: validator,
      maxLines: maxLines,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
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
                BorderSide(color: AppColors.stagePolish, width: 2)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}

// ─── Inline date picker ───────────────────────────────────────────────────────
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
        child: Row(children: [
          const Icon(Icons.calendar_today_outlined,
              size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Text(DateFormat('dd MMMM yyyy').format(value),
              style: AppTextStyles.bodyMedium),
        ]),
      ),
    );
  }
}

// ─── Next Stage Picker ────────────────────────────────────────────────────────

/// A compact row of tappable stage option cards.
/// [availableStages] is a list of (dbKey, label, icon) records.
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
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: GestureDetector(
                    onTap: () => onChanged(key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 10),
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
                              size: 18,
                              color: isSelected ? color : AppColors.textSecondary),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected ? color : AppColors.textSecondary,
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
      case 'gold':      return AppColors.stageGold;
      case 'mena':      return AppColors.stageMena;
      case 'packaging': return AppColors.stagePackaging;
      default:          return AppColors.primary;
    }
  }
}
