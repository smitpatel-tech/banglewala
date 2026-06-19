import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/design_model.dart';
import '../../../shared/models/stage_transaction_model.dart';
import '../../../shared/models/worker_model.dart';
import '../providers/stage_transaction_provider.dart';
import '../providers/workers_provider.dart';
import '../providers/metal_management_provider.dart';
import '../../inventory/repositories/designs_repository.dart';

class StageTransactionFormScreen extends ConsumerStatefulWidget {
  final bool isGive;
  final String? initialStage;

  const StageTransactionFormScreen({super.key, required this.isGive, this.initialStage});

  @override
  ConsumerState<StageTransactionFormScreen> createState() =>
      _StageTransactionFormScreenState();
}

class _StageTransactionFormScreenState
    extends ConsumerState<StageTransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();

  WorkerModel? _selectedWorker;
  DesignModel? _selectedDesign;
  DateTime _selectedDate = DateTime.now();
  StageTransactionModel? _selectedTask;

  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();
  final TextEditingController _jodiController = TextEditingController();

  // Per-size weight controllers keyed by size string e.g. "2/4"
  final Map<String, TextEditingController> _sizeControllers = {};
  // Per-size Jodi controllers keyed by size string
  final Map<String, TextEditingController> _sizeJodiControllers = {};
  // Track if Jodi was manually edited by the user
  final Map<String, bool> _jodiModified = {};

  @override
  void dispose() {
    _notesController.dispose();
    _rateController.dispose();
    _jodiController.dispose();
    for (final c in _sizeControllers.values) c.dispose();
    for (final c in _sizeJodiControllers.values) c.dispose();
    super.dispose();
  }

  TextEditingController _ctrlFor(String size) =>
      _sizeControllers.putIfAbsent(size, () => TextEditingController());

  TextEditingController _jodiCtrlFor(String size) =>
      _sizeJodiControllers.putIfAbsent(size, () => TextEditingController());

  /// Total weight across all size entries (grams).
  double get _totalWeightGrams {
    double total = 0;
    for (final c in _sizeControllers.values) {
      total += double.tryParse(c.text) ?? 0;
    }
    return total;
  }

  /// Build the size_weights map from controllers (only non-zero entries).
  Map<String, double> get _sizeWeightsMap {
    final map = <String, double>{};
    for (final e in _sizeControllers.entries) {
      final v = double.tryParse(e.value.text);
      if (v != null && v > 0) map[e.key] = v;
    }
    return map;
  }

  /// Build the size_jodi map from controllers (only non-zero entries).
  Map<String, double> get _sizeJodiMap {
    final map = <String, double>{};
    for (final e in _sizeJodiControllers.entries) {
      final v = double.tryParse(e.value.text);
      if (v != null && v > 0) map[e.key] = v;
    }
    return map;
  }

  List<String> get _activeSizes {
    final sizes = _selectedDesign?.availableSizes.toList() ??
        _selectedTask?.sizeWeightsGiven.keys.toList() ??
        [];
    return sizes
      ..sort((a, b) {
        final idxA = kAllBangleSizes.indexOf(a);
        final idxB = kAllBangleSizes.indexOf(b);
        final valA = idxA == -1 ? 999 : idxA;
        final valB = idxB == -1 ? 999 : idxB;
        return valA.compareTo(valB);
      });
  }

  void _onWorkerChanged(WorkerModel? value) {
    setState(() {
      _selectedWorker = value;
      _selectedTask = null;
      _selectedDesign = null;
      _rateController.text = value?.rate.toString() ?? '';
      for (final c in _sizeControllers.values) c.clear();
    });
  }

  void _onTaskSelected(StageTransactionModel? task) {
    setState(() {
      _selectedTask = task;
      // Auto-fill per-size weights from given
      for (final c in _sizeControllers.values) c.clear();
      for (final c in _sizeJodiControllers.values) c.clear();
      _jodiModified.clear();
      if (task != null) {
        for (final e in task.sizeWeightsGiven.entries) {
          _ctrlFor(e.key).text = e.value.toStringAsFixed(2);
        }
        // Pre-fill jodi from what was given
        for (final e in task.sizeJodiGiven.entries) {
          _jodiCtrlFor(e.key).text = e.value.toString();
        }
      }
      _updateTotalJodi();
    });
  }

  void _onDesignSelected(DesignModel design) {
    setState(() {
      _selectedDesign = design;
      for (final c in _sizeControllers.values) c.clear();
      for (final c in _sizeJodiControllers.values) c.clear();
      _jodiModified.clear();
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      // Allow up to 1 year in the past — prevents accidental 2000-era entries
      firstDate: DateTime(now.year - 1, now.month, now.day),
      // Allow up to 30 days in the future for advance scheduling
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  void _updateTotalJodi() {
    double total = 0;
    for (final c in _sizeJodiControllers.values) {
      total += double.tryParse(c.text) ?? 0;
    }
    if (total > 0) {
      _jodiController.text = total.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
    } else {
      _jodiController.text = '';
    }
  }

  // ── Give Work submit ────────────────────────────────────────────────────────

  Future<void> _submitGiveWork(WorkerModel worker) async {
    final sizeWeights = _sizeWeightsMap;
    final totalGrams = _totalWeightGrams;
    final customRate = double.tryParse(_rateController.text) ?? worker.rate;

    if (sizeWeights.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter weight for at least one size')),
      );
      return;
    }

    // Metal balance check
    final balanceAsync = ref.read(karigarMetalBalanceProvider(worker.id));
    if (balanceAsync.hasValue) {
      // Round both to 3 decimal places (milligram precision) to avoid
      // false failures from floating-point precision errors in kg→gram
      // conversion and multi-size summation.
      final balanceGrams = double.parse((balanceAsync.value! * 1000).toStringAsFixed(3));
      final roundedTotal = double.parse(totalGrams.toStringAsFixed(3));
      if (roundedTotal > balanceGrams) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Warning: Total weight (${roundedTotal.toStringAsFixed(2)}g) exceeds balance (${balanceGrams.toStringAsFixed(2)}g).'),
            backgroundColor: Colors.orange.shade800,
          ),
        );
        return;
      }
    }


    // Automatically calculate metal rate per gram based on current inventory
    double? autoMetalRatePerGram;
    if (worker.workerType == 'raw_bangles') {
      try {
        final purchases = await ref.read(metalPurchasesProvider.future);
        double totalAvailableWeight = 0;
        double totalCost = 0;
        for (final p in purchases) {
          if (p.availableWeightKg > 0) {
            totalAvailableWeight += p.availableWeightKg;
            totalCost += p.availableWeightKg * p.ratePerKg;
          }
        }
        if (totalAvailableWeight > 0) {
          autoMetalRatePerGram = (totalCost / totalAvailableWeight) / 1000;
        }
      } catch (e) {
        debugPrint('Failed to fetch metal purchases for average rate: $e');
      }
    }

    final transaction = StageTransactionModel(
      id: const Uuid().v4(),
      workerId: worker.id,
      transactionType: 'give',
      stage: worker.workerType,
      designId: _selectedDesign?.id,
      status: 'active',
      weightGiven: totalGrams,
      weightReceived: null,
      jodiGiven: double.tryParse(_jodiController.text)?.toInt(),
      jodiReceived: null,
      rate: customRate,
      amountPayable: null,
      isPaid: false,
      notes: _notesController.text.trim(),
      transactionDate: _selectedDate,
      createdAt: DateTime.now(),
      sizeWeightsGiven: sizeWeights,
      sizeJodiGiven: _sizeJodiMap,
      metalRatePerGram: autoMetalRatePerGram,
    );

    final success = await ref.read(stageTransactionActionProvider.notifier).giveWork(transaction);

    if (success && mounted) {
      ref.invalidate(manufacturingDashboardStatsProvider);
      ref.invalidate(recentTransactionsProvider);
      ref.invalidate(karigarMetalBalanceProvider(worker.id));
      ref.invalidate(rawBanglesTransactionsProvider);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Work successfully given')));
      context.pop();
    } else if (mounted) {
      final error = ref.read(stageTransactionActionProvider).error;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(formatNetworkError(error.toString()))));
    }
  }

  // ── Receive Work submit ─────────────────────────────────────────────────────

  Future<void> _submitReceiveWork(WorkerModel worker) async {
    if (_selectedTask == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an active task to receive')),
      );
      return;
    }

    final sizeWeightsReceived = _sizeWeightsMap;
    final totalReceived = _totalWeightGrams;
    final jodi = int.tryParse(_jodiController.text);
    final customRate = double.tryParse(_rateController.text) ?? worker.rate;
    final isMena = worker.isPaidPerJodi;

    double? amountPayable;
    if (isMena && jodi != null) {
      amountPayable = jodi * customRate;
    } else if (!isMena && totalReceived > 0) {
      amountPayable = (totalReceived / 1000) * customRate;
    }

    final givenWeight = _selectedTask!.weightGiven ?? 0;
    final loss = givenWeight - totalReceived;
    final batchId = _selectedTask!.batchLabel;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Receive Work'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _dialogRow('Batch', batchId),
            _dialogRow('Total Given', '${givenWeight.toStringAsFixed(2)}g'),
            _dialogRow('Total Received', '${totalReceived.toStringAsFixed(2)}g'),
            if (loss > 0)
              _dialogRow('Metal Difference', '${loss.toStringAsFixed(2)}g',
                  valueColor: Colors.red),
            if (jodi != null) _dialogRow('Approx. Jodi', '$jodi pairs'),
            if (amountPayable != null)
              _dialogRow('Amount Payable',
                  'Rs. ${NumberFormat('#,##,##0.00').format(amountPayable)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final success = await ref.read(stageTransactionActionProvider.notifier).receiveWork(
      transactionId: _selectedTask!.id,
      workerId: worker.id,
      weightReceived: totalReceived,
      jodiReceived: jodi,
      rate: customRate,
      amountPayable: amountPayable,
      notes: _notesController.text.trim(),
      receiveDate: _selectedDate,
      sizeWeightsReceived: sizeWeightsReceived,
      sizeJodiReceived: _sizeJodiMap,
    );

    if (success && mounted) {
      ref.invalidate(karigarMetalBalanceProvider(worker.id));
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Work successfully received')));
      context.pop();
    } else if (mounted) {
      final error = ref.read(stageTransactionActionProvider).error;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(formatNetworkError(error.toString()))));
    }
  }

  Widget _dialogRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.black54)),
          Text(value,
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: valueColor ?? Colors.black87)),
        ],
      ),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWorker == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a worker')),
      );
      return;
    }

    final worker = _selectedWorker!;
    if (widget.isGive) {
      if (_selectedDesign == null && !worker.isPaidPerJodi) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a design')),
        );
        return;
      }
      await _submitGiveWork(worker);
    } else {
      await _submitReceiveWork(worker);
    }
  }

  // ── Per-size weight table widget ────────────────────────────────────────────

  Widget _buildSizeWeightTable({required bool isReceive}) {
    final sizes = _activeSizes;
    if (sizes.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.orange.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
        ),
        child: Text(
          isReceive
              ? 'No sizes found in selected batch.'
              : 'No sizes configured for this design. Edit the design to add sizes.',
          style: AppTextStyles.bodySmall.copyWith(color: Colors.orange[900]),
        ),
      );
    }

    double totalGrams = 0;
    for (final size in sizes) {
      totalGrams += double.tryParse(_ctrlFor(size).text) ?? 0;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isReceive ? 'Received Weight per Size (grams)' : 'Given Weight per Size (grams)',
          style: AppTextStyles.titleMedium,
        ),
        if (isReceive)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              'Auto-filled from given weights. Edit if actual differs.',
              style: AppTextStyles.bodySmall.copyWith(color: Colors.grey[600]),
            ),
          )
        else
          const SizedBox(height: 8),
        // Resolve designs ONCE before the loop (ref.watch must not be called per-item)
        ...() {
          final designs = ref.watch(designsProvider).value ?? [];
          return sizes.map<Widget>((size) {
            final activeDesign = _selectedDesign ??
                designs.where((d) => d.id == _selectedTask?.designId).firstOrNull;
            final unitWeight = activeDesign?.weightForSize(size) ?? 0;
            final ctrl = _ctrlFor(size);
            final jodiCtrl = _jodiCtrlFor(size);

            // Auto-calculate Jodi when weight changes.
            // Only fills if Jodi field hasn't been manually edited.
            void onWeightChanged(String val) {
              if (unitWeight > 0 && !(_jodiModified[size] ?? false)) {
                final grams = double.tryParse(val) ?? 0;
                final approx = grams > 0 ? (grams / unitWeight) : 0.0;
                jodiCtrl.text = approx > 0 ? approx.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '') : '';
              }
              _updateTotalJodi();
              setState(() {});
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(size,
                            style: AppTextStyles.bodyMedium
                                .copyWith(fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: ctrl,
                          decoration: InputDecoration(
                            labelText: '$size weight (g)',
                            border: const OutlineInputBorder(),
                            isDense: true,
                            suffixText: 'g',
                          ),
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true, signed: true),
                          onChanged: (val) {
                            onWeightChanged(val.replaceAll(',', '.'));
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 110,
                        child: TextFormField(
                          controller: jodiCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Jodi',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                          onChanged: (_) {
                            _jodiModified[size] = true;
                            _updateTotalJodi();
                            setState(() {});
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }).toList();
        }(),


        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total Weight',
                  style: AppTextStyles.bodyMedium
                      .copyWith(fontWeight: FontWeight.bold)),
              Text('${totalGrams.toStringAsFixed(2)} g',
                  style: AppTextStyles.bodyMedium.copyWith(
                      color: Colors.blue[900], fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(workersProvider);
    final actionState = ref.watch(stageTransactionActionProvider);
    final designsAsync = ref.watch(designsProvider);
    final isLoading = actionState.isLoading;
    final isMena = _selectedWorker?.isPaidPerJodi ?? false;

    return Scaffold(
      backgroundColor: Colors.grey[50], // AppColors.background if available, but grey[50] is safe
      appBar: AppBar(
        title: Text(
          widget.isGive ? 'Give Work' : 'Receive Work',
          style: const TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: workersAsync.when(
        data: (allWorkers) {
          final workers = widget.initialStage != null
              ? allWorkers.where((w) => w.workerType == widget.initialStage).toList()
              : allWorkers;

          if (workers.isEmpty) {
            return Center(
              child: Text(widget.initialStage != null
                  ? 'No workers available for this stage.'
                  : 'No workers available. Add workers first.'),
            );
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                // ── Worker ───────────────────────────────────────────────
                DropdownButtonFormField<WorkerModel>(
                  value: _selectedWorker,
                  decoration: const InputDecoration(
                    labelText: 'Select Worker',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                  items: workers.map((w) => DropdownMenuItem(
                        value: w,
                        child: Text('${w.name} (${w.stageLabel})'),
                      )).toList(),
                  onChanged: isLoading ? null : _onWorkerChanged,
                  validator: (v) => v == null ? 'Please select a worker' : null,
                ),
                const SizedBox(height: 16),

                if (_selectedWorker != null) ...[

                  // ── Metal balance (Give only) ─────────────────────────
                  if (widget.isGive)
                    Consumer(builder: (context, ref, _) {
                      final bal = ref.watch(karigarMetalBalanceProvider(_selectedWorker!.id));
                      return bal.when(
                        data: (b) => Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                          ),
                          child: Row(children: [
                            const Icon(Icons.account_balance_wallet, color: Colors.blue),
                            const SizedBox(width: 12),
                            Text('Net Metal Balance: ${b.toStringAsFixed(3)} kg',
                                style: AppTextStyles.bodyMedium.copyWith(
                                    color: Colors.blue[900], fontWeight: FontWeight.bold)),
                          ]),
                        ),
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text('Error loading balance: $e'),
                      );
                    }),

                  // ── Active batch picker (Receive only) ───────────────
                  if (!widget.isGive) ...[
                    Consumer(builder: (context, ref, _) {
                      final tasksAsync = ref.watch(activeWorkerTasksProvider(_selectedWorker!.id));
                      return tasksAsync.when(
                        data: (tasks) {
                          if (tasks.isEmpty) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 16),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                              ),
                              child: Row(children: [
                                const Icon(Icons.warning_amber_rounded, color: Colors.orange),
                                const SizedBox(width: 12),
                                Expanded(child: Text('No active tasks found.',
                                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.orange[900]))),
                              ]),
                            );
                          }
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: DropdownButtonFormField<StageTransactionModel>(
                              value: _selectedTask,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Select Active Batch',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.layers_outlined),
                              ),
                              items: tasks.map((task) {
                                final batchId = task.batchLabel;
                                final dateStr = DateFormat('dd MMM, yyyy').format(task.transactionDate);
                                final designInfo = task.designName != null
                                    ? ' (${task.designNumber})'
                                    : '';
                                return DropdownMenuItem(
                                  value: task,
                                  child: Text('$batchId$designInfo — ${task.weightGiven ?? 0}g — $dateStr'),
                                );
                              }).toList(),
                              onChanged: isLoading ? null : _onTaskSelected,
                              validator: (v) => v == null ? 'Please select an active batch' : null,
                            ),
                          );
                        },
                        loading: () => const LinearProgressIndicator(),
                        error: (e, _) => Text(formatNetworkError(e)),
                      );
                    }),
                  ],

                  // ── Design search (Give only, non-mena) ───────────────
                  if (widget.isGive && !isMena) ...[
                    designsAsync.when(
                      data: (designs) => Autocomplete<DesignModel>(
                        displayStringForOption: (d) => '${d.designNumber} - ${d.nameEn}',
                        optionsBuilder: (tv) {
                          if (tv.text.isEmpty) return const Iterable<DesignModel>.empty();
                          return designs.where((d) =>
                              d.designNumber.toLowerCase().contains(tv.text.toLowerCase()) ||
                              d.nameEn.toLowerCase().contains(tv.text.toLowerCase()));
                        },
                        onSelected: _onDesignSelected,
                        fieldViewBuilder: (ctx, tec, fn, onSubmit) => TextFormField(
                          controller: tec,
                          focusNode: fn,
                          decoration: const InputDecoration(
                            labelText: 'Search Design (Number or Name)',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.search),
                          ),
                          validator: (_) =>
                              _selectedDesign == null ? 'Please select a valid design' : null,
                        ),
                      ),
                      loading: () => const LinearProgressIndicator(),
                      error: (e, _) => Text('Failed to load designs: $e'),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Per-size weight table ─────────────────────────────
                  if (!isMena &&
                      (widget.isGive ? _selectedDesign != null : _selectedTask != null)) ...[
                    _buildSizeWeightTable(isReceive: !widget.isGive),
                    const SizedBox(height: 16),
                  ],

                  // ── Mena: Jodi (Give) ─────────────────────────────────
                  if (isMena && widget.isGive) ...[
                    TextFormField(
                      controller: _jodiController,
                      decoration: const InputDecoration(
                        labelText: 'Quantity Given (Jodi)',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.animation),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => Validators.nonNegativeNumber(v, fieldName: 'Quantity'),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Approx. Jodi (Non-mena) ─────────────────
                  if (!isMena) ...[
                    TextFormField(
                      controller: _jodiController,
                      decoration: const InputDecoration(
                        labelText: 'Approximate Jodi',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.animation),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 16),
                  ],

                  // ── Rate ──────────────────────────────────────────────
                  TextFormField(
                    controller: _rateController,
                    decoration: InputDecoration(
                      labelText: 'Rate per ${isMena ? 'Jodi' : 'kg'} (Rs.)',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.currency_rupee),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) => Validators.nonNegativeNumber(v, fieldName: 'Rate'),
                    enabled: !isLoading,
                  ),
                  const SizedBox(height: 16),



                  // ── Date ──────────────────────────────────────────────
                  InkWell(
                    onTap: () => _selectDate(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 15),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today,
                              size: 18, color: Colors.grey),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              DateFormat('dd MMM yyyy').format(_selectedDate),
                            ),
                          ),
                          Text(
                            'Date',
                            style: TextStyle(
                                color: Colors.grey[600], fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Notes ─────────────────────────────────────────────
                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notes (Optional)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.note),
                    ),
                    maxLines: 2,
                    enabled: !isLoading,
                  ),
                  const SizedBox(height: 32),

                  // ── Submit ────────────────────────────────────────────
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.isGive ? Colors.blue : Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ))
                          : Text(
                              widget.isGive ? 'Record Given Work' : 'Record Received Work',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text(formatNetworkError(error))),
      ),
    );
  }
}
