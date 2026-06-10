import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../models/customer_model.dart';
import '../models/invoice_item_model.dart';
import '../providers/create_invoice_provider.dart';
import '../repositories/customers_repository.dart';
import '../repositories/invoices_repository.dart';
import '../utils/gst_calculator.dart';
import '../../inventory/providers/stock_providers.dart';
import '../../inventory/repositories/manual_stock_repository.dart';

// ── Create Invoice Screen ─────────────────────────────────────────────────────

class CreateInvoiceScreen extends ConsumerStatefulWidget {
  const CreateInvoiceScreen({super.key});

  @override
  ConsumerState<CreateInvoiceScreen> createState() =>
      _CreateInvoiceScreenState();
}

class _CreateInvoiceScreenState extends ConsumerState<CreateInvoiceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesCtrl = TextEditingController();
  bool _customerSearchExpanded = false;
  final _customerSearchCtrl = TextEditingController();
  List<CustomerModel> _filteredCustomers = [];
  List<CustomerModel> _allCustomers = [];
  bool _loadingCustomers = false;
  // stockEntryId → { size → qty } — collected from the stock picker
  Map<String, Map<String, double>> _pendingDeductions = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(createInvoiceProvider.notifier).reset();
      _loadCustomers();
    });
  }

  Future<void> _loadCustomers() async {
    setState(() => _loadingCustomers = true);
    try {
      final repo = ref.read(customersRepositoryProvider);
      final customers = await repo.fetchCustomers();
      setState(() {
        _allCustomers = customers;
        _filteredCustomers = customers;
        _loadingCustomers = false;
      });
    } catch (e) {
      debugPrint('Error loading customers: $e');
      setState(() => _loadingCustomers = false);
    }
  }

  void _filterCustomers(String q) {
    final lower = q.toLowerCase();
    setState(() {
      _filteredCustomers = _allCustomers.where((c) {
        return c.businessName.toLowerCase().contains(lower) ||
            (c.gstin?.toLowerCase().contains(lower) ?? false);
      }).toList();
    });
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    _customerSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final notifier = ref.read(createInvoiceProvider.notifier);
    final state = ref.read(createInvoiceProvider);

    if (!state.isValid) {
      String errorMsg = 'Please check the form';
      if (state.selectedCustomer == null) {
        errorMsg = 'Please select a customer';
      } else if (state.items.isEmpty) {
        errorMsg = 'Please add at least one item';
      } else {
        errorMsg = 'Ensure all items have a valid Qty and Rate (> 0)';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final invoice = await notifier.submit();
    if (!mounted) return;

    if (invoice != null) {
      // Deduct stock for all items picked from manual inventory
      if (_pendingDeductions.isNotEmpty) {
        final repo = ref.read(manualStockRepositoryProvider);
        for (final deductEntry in _pendingDeductions.entries) {
          for (final sizeEntry in deductEntry.value.entries) {
            try {
              await repo.deductStock(
                id: deductEntry.key,
                size: sizeEntry.key,
                qty: sizeEntry.value,
              );
            } catch (e) {
              debugPrint('Stock deduction failed for ${deductEntry.key}: $e');
            }
          }
        }
        // Refresh stock view
        ref.invalidate(manualStockRawProvider);
        ref.invalidate(completedBatchesRawProvider);
        _pendingDeductions = {};
      }

      ref.invalidate(billingDashboardStatsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Invoice ${invoice.invoiceNumber} created successfully'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    } else {
      final error = ref.read(createInvoiceProvider).error;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $error'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createInvoiceProvider);
    final breakdown = state.gstBreakdown;
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Create Invoice', style: AppTextStyles.headlineSmall),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                children: [
                  _buildCustomerSection(state),
                  const SizedBox(height: 14),
                  _buildInvoiceMeta(state),
                  const SizedBox(height: 14),
                  _buildLineItemsSection(state),
                  const SizedBox(height: 100), // padding for sticky footer
                ],
              ),
            ),
            _buildStickyFooter(breakdown, fmt, state),
          ],
        ),
      ),
    );
  }

  // ── Customer picker ──────────────────────────────────────────────────────────

  Widget _buildCustomerSection(CreateInvoiceState state) {
    return _card(
      title: 'Customer',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state.selectedCustomer != null) ...[
            _buildSelectedCustomerTile(state.selectedCustomer!),
          ] else ...[
            if (!_customerSearchExpanded)
              GestureDetector(
                onTap: () => setState(() => _customerSearchExpanded = true),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search, color: AppColors.textHint, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Search or select customer...',
                          style: AppTextStyles.bodyMedium
                              .copyWith(color: AppColors.textHint),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              TextField(
                controller: _customerSearchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search or select customer...',
                  prefixIcon: Icon(Icons.search, size: 20),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: _filterCustomers,
              ),
              const SizedBox(height: 8),
              _loadingCustomers
                  ? const Center(child: CircularProgressIndicator())
                  : Container(
                      constraints: const BoxConstraints(maxHeight: 200),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: _filteredCustomers.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                'No customers found',
                                style: AppTextStyles.bodySmall
                                    .copyWith(color: AppColors.textSecondary),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: _filteredCustomers.length,
                              itemBuilder: (ctx, i) {
                                final c = _filteredCustomers[i];
                                return ListTile(
                                  dense: true,
                                  title: Text(c.businessName,
                                      style: AppTextStyles.bodyMedium),
                                  subtitle: c.gstin != null
                                      ? Text(c.gstin!,
                                          style: AppTextStyles.caption)
                                      : null,
                                  trailing: c.state != 'Gujarat'
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.warningLight,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text('Interstate',
                                              style: AppTextStyles.caption
                                                  .copyWith(
                                                      color: AppColors.warning)),
                                        )
                                      : null,
                                  onTap: () {
                                    ref
                                        .read(createInvoiceProvider.notifier)
                                        .setCustomer(c);
                                    setState(() {
                                      _customerSearchExpanded = false;
                                      _customerSearchCtrl.clear();
                                    });
                                  },
                                );
                              },
                            ),
                    ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSelectedCustomerTile(CustomerModel c) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary,
            radius: 18,
            child: Text(
              c.businessName.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.businessName, style: AppTextStyles.bodyMediumMedium),
                if (c.gstin != null)
                  Text(c.gstin!, style: AppTextStyles.caption),
                Row(
                  children: [
                    Text(c.state, style: AppTextStyles.caption),
                    if (!c.isGujaratCustomer) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.warningLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('IGST 3%',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.warning)),
                      ),
                    ] else ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.successLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('CGST+SGST',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.success)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close,
                size: 18, color: AppColors.textSecondary),
            onPressed: () {
              ref.read(createInvoiceProvider.notifier).setCustomer(null);
            },
          ),
        ],
      ),
    );
  }

  // ── Invoice Metadata ────────────────────────────────────────────────────────

  Widget _buildInvoiceMeta(CreateInvoiceState state) {
    return _card(
      title: 'Invoice Details',
      child: Column(
        children: [
          // Date picker
          InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: state.invoiceDate,
                firstDate: DateTime(2020),
                lastDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (picked != null) {
                ref.read(createInvoiceProvider.notifier).setDate(picked);
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today,
                      size: 18, color: AppColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      DateFormat('dd MMMM yyyy').format(state.invoiceDate),
                      style: AppTextStyles.bodyMedium,
                    ),
                  ),
                  Text('Invoice Date',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textHint)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Notes
          TextFormField(
            controller: _notesCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Notes (optional)',
              filled: true,
              fillColor: AppColors.surfaceVariant,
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
            ),
            onChanged: (v) =>
                ref.read(createInvoiceProvider.notifier).setNotes(v),
          ),
        ],
      ),
    );
  }

  // ── Line Items ──────────────────────────────────────────────────────────────

  Widget _buildLineItemsSection(CreateInvoiceState state) {
    return _card(
      title: 'Items',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // "From Stock" button
          OutlinedButton.icon(
            icon: const Icon(Icons.inventory_2_outlined, size: 15),
            label: const Text('From Stock'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => _openStockPicker(state),
          ),
          const SizedBox(width: 6),
          // "Add Manual" button
          TextButton.icon(
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add Item'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(fontSize: 12),
            ),
            onPressed: () =>
                ref.read(createInvoiceProvider.notifier).addItem(),
          ),
        ],
      ),
      child: state.items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 40,
                        color: AppColors.textHint.withValues(alpha: 0.5)),
                    const SizedBox(height: 8),
                    Text(
                      'No items yet',
                      style: AppTextStyles.bodyMediumMedium
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap "Add Item" to enter manually\nor "From Stock" to pick from inventory',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textHint),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: state.items.asMap().entries.map((entry) {
                return _LineItemRow(
                  index: entry.key,
                  item: entry.value,
                  onUpdate: (updated) {
                    ref
                        .read(createInvoiceProvider.notifier)
                        .updateItem(entry.key, updated);
                  },
                  onRemove: () {
                    ref
                        .read(createInvoiceProvider.notifier)
                        .removeItem(entry.key);
                  },
                );
              }).toList(),
            ),
    );
  }

  // ── Stock Picker Bottom Sheet ────────────────────────────────────────────────

  Future<void> _openStockPicker(CreateInvoiceState state) async {
    final result = await Navigator.of(context).push<List<dynamic>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => const _StockPickerScreen(),
      ),
    );
    if (result != null && result.length == 2) {
      final items = result[0] as List<InvoiceItemModel>;
      final deductions = result[1] as Map<String, Map<String, double>>;

      for (final item in items) {
        ref.read(createInvoiceProvider.notifier).addSpecificItem(item);
      }
      // Merge deductions into our pending map
      deductions.forEach((entryId, sizes) {
        _pendingDeductions.putIfAbsent(entryId, () => {});
        sizes.forEach((size, qty) {
          _pendingDeductions[entryId]![size] =
              (_pendingDeductions[entryId]![size] ?? 0) + qty;
        });
      });
    }
  }

  // ── Sticky Footer ───────────────────────────────────────────────────────────

  Widget _buildStickyFooter(
      GstBreakdown breakdown, NumberFormat fmt, CreateInvoiceState state) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -4),
          )
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Summary rows
          _summaryRow('Subtotal', '₹${fmt.format(breakdown.subtotal)}'),
          if (!breakdown.isInterstate) ...[
            _summaryRow('CGST (1.5%)', '₹${fmt.format(breakdown.cgst)}'),
            _summaryRow('SGST (1.5%)', '₹${fmt.format(breakdown.sgst)}'),
          ] else
            _summaryRow('IGST (3%)', '₹${fmt.format(breakdown.igst)}'),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Grand Total', style: AppTextStyles.headlineSmall),
              Text(
                '₹${fmt.format(breakdown.grandTotal)}',
                style: AppTextStyles.headlineSmall
                    .copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Submit
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: state.isSubmitting ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: state.isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Create Invoice',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary)),
          Text(value, style: AppTextStyles.bodySmall),
        ],
      ),
    );
  }

  Widget _card({
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(title, style: AppTextStyles.headlineSmall),
              if (trailing != null) ...[
                const Spacer(),
                trailing,
              ],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

// ── Stock Picker Bottom Sheet ─────────────────────────────────────────────────

class _StockItem {
  final String id;             // composite: '{stockEntryId}_{size}'
  final String stockEntryId;   // raw manual_stock_entries UUID (empty for batches)
  final String name;
  final String designNum;
  final String designId;       // designs UUID
  final String batchLabel;
  final String size;
  final double quantity;
  final String unit;
  final String? imageUrl;

  _StockItem({
    required this.id,
    required this.stockEntryId,
    required this.name,
    required this.designNum,
    required this.designId,
    required this.batchLabel,
    required this.size,
    required this.quantity,
    required this.unit,
    this.imageUrl,
  });
}

class _StockPickerScreen extends ConsumerStatefulWidget {
  const _StockPickerScreen();

  @override
  ConsumerState<_StockPickerScreen> createState() => _StockPickerScreenState();
}

class _StockPickerScreenState extends ConsumerState<_StockPickerScreen> {
  final _searchCtrl = TextEditingController();
  final Map<String, double> _selectedQty = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _confirm(List<_StockItem> items) {
    final invoiceItems = <InvoiceItemModel>[];
    // deductionMap: { stockEntryId → { size → qty } }
    final Map<String, Map<String, double>> deductionMap = {};
    int sortOrder = 0;

    for (final entry in _selectedQty.entries) {
      if (entry.value <= 0) continue;

      final stock = items.firstWhere(
        (s) => s.id == entry.key,
        orElse: () => _StockItem(
          id: '', stockEntryId: '', name: '', designNum: '',
          designId: '', batchLabel: '', size: '', quantity: 0, unit: ''),
      );
      if (stock.id.isEmpty) continue;

      final description = [stock.designNum, stock.name]
          .where((s) => s.isNotEmpty)
          .join(' — ');

      invoiceItems.add(
        InvoiceItemModel.draft(sortOrder: sortOrder).copyWith(
          description: description,
          designId: stock.designId.isNotEmpty ? stock.designId : null,
          designName: stock.name,
          quantity: entry.value,
          unit: stock.unit,
          size: stock.size,
        ),
      );
      sortOrder++;

      // Track which manual stock entry to deduct from
      if (stock.stockEntryId.isNotEmpty) {
        deductionMap.putIfAbsent(stock.stockEntryId, () => {});
        deductionMap[stock.stockEntryId]![stock.size] =
            (deductionMap[stock.stockEntryId]![stock.size] ?? 0) + entry.value;
      }
    }

    if (mounted) {
      Navigator.of(context).pop(<dynamic>[invoiceItems, deductionMap]);
    }
  }

  List<_StockItem> _buildAllItems(List<UnifiedStockItem> unifiedItems) {
    final List<_StockItem> allItems = [];
    for (final item in unifiedItems) {
      item.sizesJodi.forEach((size, qty) {
        if (qty <= 0) return;
        final id = item.isManual
            ? '${item.manual!.id}_$size'
            : '${item.batch!.masterBatchId}_$size';
        allItems.add(_StockItem(
          id: id,
          // Only manual stock entries can be deducted by the app
          stockEntryId: item.isManual ? item.manual!.id : '',
          name: item.designName,
          designNum: item.designNumber,
          designId: item.isManual ? item.manual!.designId : '',
          batchLabel: item.batchLabel ?? (item.isManual ? 'Manual' : ''),
          size: size,
          quantity: qty,
          unit: 'Pairs',
          imageUrl: item.designPhotoUrl,
        ));
      });
    }
    return allItems;
  }

  @override
  Widget build(BuildContext context) {
    final rawBatchesAsync = ref.watch(stockBatchesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Select from Stock'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        actions: [
           IconButton(
             icon: const Icon(Icons.close),
             onPressed: () => Navigator.of(context).pop(),
           ),
        ],
      ),
      body: Column(
        children: [
          // Search
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by design name, number, or size...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          // List
          Expanded(
            child: rawBatchesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Error loading stock: $e',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.error)),
                ),
              ),
              data: (unifiedItems) {
                final allItems = _buildAllItems(unifiedItems);

                final query = _searchCtrl.text.toLowerCase();
                final filtered = allItems.where((item) {
                  return item.name.toLowerCase().contains(query) ||
                      item.designNum.toLowerCase().contains(query) ||
                      item.size.toLowerCase().contains(query) ||
                      item.batchLabel.toLowerCase().contains(query);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inventory_2_outlined,
                            size: 48, color: AppColors.textHint),
                        const SizedBox(height: 12),
                        Text('No stock found',
                            style: AppTextStyles.bodyMedium),
                        Text('Try a different search term',
                            style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final item = filtered[i];
                    final id = item.id;
                    final name = item.name;
                    final designNum = item.designNum;
                    final size = item.size;
                    final availQty = item.quantity;
                    final unit = item.unit;
                    final selectedQty = _selectedQty[id] ?? 0;
                    final isSelected = selectedQty > 0;
                    final imageUrl = item.imageUrl;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (selectedQty == 0) {
                            _selectedQty[id] = availQty;
                          } else {
                            _selectedQty.remove(id);
                          }
                        });
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.06)
                            : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                            width: isSelected ? 1.5 : 1,
                          ),
                          boxShadow: isSelected
                              ? null
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.03),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  )
                                ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (imageUrl != null && imageUrl.isNotEmpty) ...[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: imageUrl,
                                    width: 50,
                                    height: 50,
                                    fit: BoxFit.cover,
                                    errorWidget: (context, url, error) => Container(
                                      width: 50,
                                      height: 50,
                                      color: AppColors.surfaceVariant,
                                      child: const Icon(Icons.image_not_supported, size: 20, color: AppColors.textHint),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ] else ...[
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceVariant,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(Icons.image_outlined, size: 20, color: AppColors.textHint),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(name,
                                        style: AppTextStyles
                                            .bodyMediumMedium),
                                    if (designNum.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        '#$designNum',
                                        style: AppTextStyles.caption
                                            .copyWith(
                                          color: AppColors.primary,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceVariant,
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'Size: $size',
                                            style: AppTextStyles.caption.copyWith(fontSize: 10),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          'Avail: ${_fmtQty(availQty)} $unit',
                                          style: AppTextStyles.caption.copyWith(
                                            color: availQty > 0
                                                ? AppColors.success
                                                : AppColors.error,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                GestureDetector(
                                  onTap: () {
                                    showDialog(
                                      context: context,
                                      builder: (ctx) {
                                        final ctrl = TextEditingController(text: selectedQty.toInt().toString());
                                        return AlertDialog(
                                          title: const Text('Enter Quantity'),
                                          content: TextField(
                                            controller: ctrl,
                                            keyboardType: TextInputType.number,
                                            autofocus: true,
                                            decoration: InputDecoration(
                                              hintText: 'Max: ${availQty.toInt()} $unit',
                                              suffixIcon: TextButton(
                                                onPressed: () => ctrl.text = availQty.toInt().toString(),
                                                child: const Text('MAX'),
                                              ),
                                            ),
                                            onSubmitted: (v) {
                                              final val = double.tryParse(v);
                                              if (val != null) {
                                                setState(() {
                                                  if (val <= 0) {
                                                    _selectedQty.remove(id);
                                                  } else {
                                                    _selectedQty[id] = val.clamp(0, availQty);
                                                  }
                                                });
                                              }
                                              Navigator.of(ctx).pop();
                                            },
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.of(ctx).pop(),
                                              child: const Text('Cancel'),
                                            ),
                                            FilledButton(
                                              onPressed: () {
                                                final val = double.tryParse(ctrl.text);
                                                if (val != null) {
                                                  setState(() {
                                                    if (val <= 0) {
                                                      _selectedQty.remove(id);
                                                    } else {
                                                      _selectedQty[id] = val.clamp(0, availQty);
                                                    }
                                                  });
                                                }
                                                Navigator.of(ctx).pop();
                                              },
                                              child: const Text('Confirm'),
                                            ),
                                          ],
                                        );
                                      },
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      selectedQty.toInt().toString(),
                                      style: AppTextStyles.bodyMediumMedium.copyWith(color: Colors.white),
                                    ),
                                  ),
                                )
                              else
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: const BoxDecoration(
                                    color: AppColors.surfaceVariant,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.add, size: 18, color: AppColors.primary),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          // Confirm bar
          rawBatchesAsync.maybeWhen(
            data: (unifiedItems) {
              final totalSelected = _selectedQty.values.fold(0.0, (a, b) => a + b);
              final selectedCount = _selectedQty.values.where((v) => v > 0).length;

              if (selectedCount > 0) {
                final allItems = _buildAllItems(unifiedItems);

                return Container(
                  color: AppColors.surface,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  decoration: BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      )
                    ],
                  ),
                  child: SafeArea(
                    child: FilledButton(
                      onPressed: () => _confirm(allItems),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        'Add $selectedCount item${selectedCount > 1 ? 's' : ''} · ${_fmtQty(totalSelected)} total qty',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  String _fmtQty(double qty) {
    if (qty == qty.roundToDouble()) return qty.toInt().toString();
    return qty.toStringAsFixed(1);
  }
}

// ── Line Item Row Widget ──────────────────────────────────────────────────────

class _LineItemRow extends StatefulWidget {
  final int index;
  final InvoiceItemModel item;
  final ValueChanged<InvoiceItemModel> onUpdate;
  final VoidCallback onRemove;

  const _LineItemRow({
    required this.index,
    required this.item,
    required this.onUpdate,
    required this.onRemove,
  });

  @override
  State<_LineItemRow> createState() => _LineItemRowState();
}

class _LineItemRowState extends State<_LineItemRow> {
  late TextEditingController _descCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _rateCtrl;
  String _unit = 'Pairs';
  String? _size;
  final _sizes = ['', '2/2', '2/4', '2/6', '2/8', '2/10'];
  final _units = ['Pairs', 'Dozen', 'Box', 'Kg', 'Piece'];

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _qtyCtrl = TextEditingController(
        text: widget.item.quantity > 0 ? widget.item.quantity.toString() : '');
    _rateCtrl = TextEditingController(
        text: widget.item.rate > 0 ? widget.item.rate.toString() : '');
    _unit = widget.item.unit;
    _size = widget.item.size;
  }

  @override
  void didUpdateWidget(_LineItemRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync if description changed externally (e.g. from stock picker)
    if (widget.item.description != oldWidget.item.description &&
        _descCtrl.text != widget.item.description) {
      _descCtrl.text = widget.item.description;
    }
    if (widget.item.quantity != oldWidget.item.quantity &&
        widget.item.quantity > 0) {
      final txt = widget.item.quantity.toString();
      if (_qtyCtrl.text != txt) _qtyCtrl.text = txt;
    }
    if (widget.item.unit != oldWidget.item.unit) {
      _unit = widget.item.unit;
    }
    if (widget.item.size != oldWidget.item.size) {
      _size = widget.item.size;
    }
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  void _notify() {
    final qty = double.tryParse(_qtyCtrl.text) ?? 0;
    final rate = double.tryParse(_rateCtrl.text) ?? 0;
    widget.onUpdate(widget.item.copyWith(
      description: _descCtrl.text,
      quantity: qty,
      rate: rate,
      unit: _unit,
      size: _size?.isEmpty == true ? null : _size,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');
    final total = (double.tryParse(_qtyCtrl.text) ?? 0) *
        (double.tryParse(_rateCtrl.text) ?? 0) *
        1.03; // incl 3% GST

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Item ${widget.index + 1}',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.primary)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, size: 18, color: AppColors.error),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: widget.onRemove,
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(
              hintText: 'Description *',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => _notify(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: _size ?? '',
                  decoration: const InputDecoration(
                    labelText: 'Size',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: _sizes
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.isEmpty ? '—' : s),
                          ))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _size = v);
                    _notify();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: _unit,
                  decoration: const InputDecoration(
                    labelText: 'Unit',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: _units
                      .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                      .toList(),
                  onChanged: (v) {
                    setState(() => _unit = v ?? 'Pairs');
                    _notify();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Qty *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
                  ],
                  onChanged: (_) => _notify(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _rateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Rate (₹) *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
                  ],
                  onChanged: (_) => _notify(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 13),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary)),
                      Text(
                        '₹${fmt.format(total)}',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
