import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/validators.dart';
import '../../../shared/models/stage_transaction_model.dart';
import '../../../shared/models/worker_model.dart';
import '../../../shared/models/design_model.dart';
import '../providers/stage_transaction_provider.dart';
import '../providers/workers_provider.dart';
import '../providers/karigar_metal_balance_provider.dart';
import '../../inventory/repositories/designs_repository.dart';

class StageTransactionFormScreen extends ConsumerStatefulWidget {
  final bool isGive; // true for 'Give Work', false for 'Receive Work'
  final String? initialStage; // optional, to pre-filter workers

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

  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _jodiController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _rateController = TextEditingController();

  double _approximateSets = 0.0;

  @override
  void initState() {
    super.initState();
    _weightController.addListener(_calculateApproxSets);
  }

  @override
  void dispose() {
    _weightController.removeListener(_calculateApproxSets);
    _weightController.dispose();
    _jodiController.dispose();
    _notesController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  void _calculateApproxSets() {
    if (_selectedDesign == null || _weightController.text.isEmpty) {
      setState(() => _approximateSets = 0.0);
      return;
    }
    final weightGivenGrams = double.tryParse(_weightController.text) ?? 0.0;
    final designWeight = _selectedDesign!.weightGm;
    if (designWeight != null && designWeight > 0) {
      setState(() {
        _approximateSets = weightGivenGrams / designWeight;
      });
    } else {
      setState(() => _approximateSets = 0.0);
    }
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2101),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedWorker == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a worker')),
      );
      return;
    }
    if (widget.isGive && _selectedDesign == null && !(_selectedWorker!.isPaidPerJodi)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a design')),
        );
        return;
    }

    final worker = _selectedWorker!;
    final weight = double.tryParse(_weightController.text);
    final jodi = int.tryParse(_jodiController.text);
    final customRate = double.tryParse(_rateController.text) ?? worker.rate;

    if (weight == null && jodi == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter weight or jodi')),
      );
      return;
    }

    double? amountPayable;
    if (!widget.isGive) {
      // Calculate payable amount when receiving work
      if (worker.isPaidPerJodi && jodi != null) {
        amountPayable = jodi * customRate;
      } else if (worker.isPaidPerKg && weight != null) {
        amountPayable = (weight / 1000) * customRate;
      }
    }

    final transaction = StageTransactionModel(
      id: const Uuid().v4(),
      workerId: worker.id,
      transactionType: widget.isGive ? 'give' : 'receive',
      stage: worker.workerType,
      designId: _selectedDesign?.id,
      weightGiven: widget.isGive ? weight : null,
      weightReceived: !widget.isGive ? weight : null,
      jodiGiven: widget.isGive ? jodi : null,
      jodiReceived: !widget.isGive ? jodi : null,
      rate: customRate,
      amountPayable: amountPayable,
      isPaid: false, 
      notes: _notesController.text.trim(),
      transactionDate: _selectedDate,
      createdAt: DateTime.now(),
    );

    final actionNotifier = ref.read(stageTransactionActionProvider.notifier);
    final success = widget.isGive
        ? await actionNotifier.giveWork(transaction)
        : await actionNotifier.receiveWork(transaction);

    if (success && mounted) {
      ref.invalidate(manufacturingDashboardStatsProvider);
      ref.invalidate(recentTransactionsProvider);
      if (widget.isGive) {
         ref.invalidate(karigarMetalBalanceProvider(worker.id));
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Work successfully ${widget.isGive ? 'given' : 'received'}')),
      );
      context.pop();
    } else if (mounted) {
      final error = ref.read(stageTransactionActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${error.toString()}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(workersProvider);
    final actionState = ref.watch(stageTransactionActionProvider);
    final designsAsync = ref.watch(designsProvider);
    final isLoading = actionState.isLoading;

    final isMena = _selectedWorker?.isPaidPerJodi ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isGive ? 'Give Work' : 'Receive Work'),
        backgroundColor: widget.isGive ? Colors.blue : Colors.green,
        foregroundColor: Colors.white,
      ),
      body: workersAsync.when(
        data: (allWorkers) {
          final workers = widget.initialStage != null 
              ? allWorkers.where((w) => w.workerType == widget.initialStage).toList()
              : allWorkers;

          if (workers.isEmpty) {
            return Center(
              child: Text(widget.initialStage != null
                  ? 'No workers available for this stage. Add workers first.'
                  : 'No workers available. Add workers first.'),
            );
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16.0),
              children: [
                DropdownButtonFormField<WorkerModel>(
                  initialValue: _selectedWorker,
                  decoration: const InputDecoration(
                    labelText: 'Select Worker',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                  items: workers.map((worker) {
                    return DropdownMenuItem<WorkerModel>(
                      value: worker,
                      child: Text('${worker.name} (${worker.stageLabel})'),
                    );
                  }).toList(),
                  onChanged: isLoading
                      ? null
                      : (value) {
                          setState(() {
                            _selectedWorker = value;
                            _weightController.clear();
                            _jodiController.clear();
                            _rateController.text = value?.rate.toString() ?? '';
                            _selectedDesign = null;
                            _calculateApproxSets();
                          });
                        },
                  validator: (v) =>
                      v == null ? 'Please select a worker' : null,
                ),
                const SizedBox(height: 16),

                // Progressive Disclosure: Only show the rest if worker is selected
                if (_selectedWorker != null) ...[
                  
                  // Net Metal Balance Info Box (Only for Give Work)
                  if (widget.isGive) ...[
                     Consumer(builder: (context, ref, child) {
                        final balanceAsync = ref.watch(karigarMetalBalanceProvider(_selectedWorker!.id));
                        return balanceAsync.when(
                          data: (balance) {
                             return Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.account_balance_wallet, color: Colors.blue),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Net Metal Balance: ${balance.toStringAsFixed(3)} kg',
                                        style: AppTextStyles.bodyMedium.copyWith(color: Colors.blue[900], fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                          },
                          loading: () => const Center(child: CircularProgressIndicator()),
                          error: (err, stack) => Text('Error loading balance: $err'),
                        );
                     }),
                     const SizedBox(height: 16),
                  ],

                  // Design Search (Only for Give Work and not Mena)
                  if (widget.isGive && !isMena) ...[
                     designsAsync.when(
                        data: (designs) {
                          return Autocomplete<DesignModel>(
                            displayStringForOption: (DesignModel option) => '${option.designNumber} - ${option.nameEn}',
                            optionsBuilder: (TextEditingValue textEditingValue) {
                              if (textEditingValue.text.isEmpty) {
                                return const Iterable<DesignModel>.empty();
                              }
                              return designs.where((DesignModel design) {
                                return design.designNumber.toLowerCase().contains(textEditingValue.text.toLowerCase()) ||
                                       design.nameEn.toLowerCase().contains(textEditingValue.text.toLowerCase());
                              });
                            },
                            onSelected: (DesignModel selection) {
                              setState(() {
                                _selectedDesign = selection;
                                _calculateApproxSets();
                              });
                            },
                            fieldViewBuilder: (BuildContext context, TextEditingController textEditingController, FocusNode focusNode, VoidCallback onFieldSubmitted) {
                              return TextFormField(
                                controller: textEditingController,
                                focusNode: focusNode,
                                decoration: const InputDecoration(
                                  labelText: 'Search Design (Number or Name)',
                                  border: OutlineInputBorder(),
                                  prefixIcon: Icon(Icons.search),
                                ),
                                validator: (value) {
                                  if (_selectedDesign == null) {
                                     return 'Please select a valid design from the list';
                                  }
                                  return null;
                                },
                              );
                            },
                          );
                        },
                        loading: () => const LinearProgressIndicator(),
                        error: (err, stack) => Text('Failed to load designs: $err'),
                     ),
                     const SizedBox(height: 16),
                  ],

                  if (!isMena)
                    TextFormField(
                      controller: _weightController,
                      decoration: InputDecoration(
                        labelText: widget.isGive
                            ? 'Weight Given (grams)'
                            : 'Weight Received (grams)',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.monitor_weight_outlined),
                      ),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => Validators.nonNegativeNumber(v, fieldName: 'Weight'),
                      enabled: !isLoading,
                    ),
                  if (isMena)
                    TextFormField(
                      controller: _jodiController,
                      decoration: InputDecoration(
                        labelText: widget.isGive
                            ? 'Quantity Given (Jodi)'
                            : 'Quantity Received (Jodi)',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.animation),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => Validators.nonNegativeNumber(v, fieldName: 'Quantity'),
                      enabled: !isLoading,
                    ),
                  
                  const SizedBox(height: 16),
                  
                  // Rate Field (Editable)
                  TextFormField(
                      controller: _rateController,
                      decoration: InputDecoration(
                        labelText: 'Rate per ${isMena ? 'Jodi' : 'kg'} (₹)',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.currency_rupee),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => Validators.nonNegativeNumber(v, fieldName: 'Rate'),
                      enabled: !isLoading,
                  ),

                  const SizedBox(height: 16),

                  // Date Picker Field
                  InkWell(
                    onTap: () => _selectDate(context),
                    child: IgnorePointer(
                      child: TextFormField(
                        controller: TextEditingController(text: DateFormat('dd MMM yyyy').format(_selectedDate)),
                        decoration: const InputDecoration(
                          labelText: 'Date',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.calendar_today),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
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

                  // Approximate Sets Info (Only for Give Work)
                  if (widget.isGive && !isMena && _selectedDesign != null && _approximateSets > 0) ...[
                     const SizedBox(height: 16),
                     Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calculate, color: Colors.amber),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Approximate Sets: ${_approximateSets.toStringAsFixed(1)}',
                                style: AppTextStyles.bodyMedium.copyWith(color: Colors.amber[900], fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],

                  const SizedBox(height: 32),
                  SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isLoading ? null : _submitForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: widget.isGive ? Colors.blue : Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              widget.isGive
                                  ? 'Record Given Work'
                                  : 'Record Received Work',
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                  if (!widget.isGive && _selectedWorker != null) ...[
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, color: Colors.green),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'The payable amount will be calculated automatically based on the entered rate (₹${_rateController.text}/${isMena ? 'Jodi' : 'kg'}) and sent to the Billing section.',
                              style: AppTextStyles.bodySmall.copyWith(color: Colors.green[800]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('Error: $error')),
      ),
    );
  }
}
