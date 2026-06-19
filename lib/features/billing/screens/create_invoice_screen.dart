
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/invoice_item_model.dart';
import '../providers/create_invoice_provider.dart';
import '../repositories/invoices_repository.dart';
import '../../inventory/repositories/manual_stock_repository.dart';
import '../../inventory/providers/stock_providers.dart';
import 'widgets/invoice_customer_picker.dart';
import 'widgets/invoice_meta_card.dart';
import 'widgets/invoice_line_items_card.dart';
import 'widgets/invoice_totals_footer.dart';
import 'widgets/stock_picker_screen.dart';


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

  /// stockEntryId → { size → qty } collected from the stock picker.
  Map<String, Map<String, double>> _pendingDeductions = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(createInvoiceProvider.notifier).reset();
    });
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  // ── Stock picker navigation ───────────────────────────────────────────────

  Future<void> _openStockPicker() async {
    final result = await Navigator.of(context).push<List<dynamic>>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => const StockPickerScreen(),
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

  // ── Submit ────────────────────────────────────────────────────────────────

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
      // Deduct stock for all items picked from inventory
      if (_pendingDeductions.isNotEmpty) {
        final repo = ref.read(manualStockRepositoryProvider);
        final profile = ref.read(currentProfileProvider);
        final userId = profile?.id ?? '';

        for (final deductEntry in _pendingDeductions.entries) {
          final key = deductEntry.key;
          for (final sizeEntry in deductEntry.value.entries) {
            try {
              if (key.startsWith('BATCH:')) {
                // Factory batch — insert a batch_sale record
                final masterBatchId = key.substring(6); // strip 'BATCH:'
                await repo.deductBatchStock(
                  masterBatchId: masterBatchId,
                  invoiceId: invoice.id,
                  size: sizeEntry.key,
                  jodiCount: sizeEntry.value,
                  userId: userId,
                );
              } else {
                // Manual stock entry — record a non-destructive sale so that
                // deleting the invoice automatically restores the stock.
                await repo.recordManualStockSale(
                  manualStockId: key,
                  invoiceId: invoice.id,
                  size: sizeEntry.key,
                  jodiCount: sizeEntry.value,
                  userId: userId,
                );
              }
            } catch (e) {
              debugPrint('Stock deduction failed for $key: $e');
            }
          }
        }
        ref.invalidate(manualStockRawProvider);
        ref.invalidate(completedBatchesRawProvider);
        ref.invalidate(batchSalesRawProvider);
        ref.invalidate(manualStockSalesRawProvider);
        _pendingDeductions = {};
      }

      ref.invalidate(billingDashboardStatsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Invoice ${invoice.invoiceNumber} created successfully'),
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


  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createInvoiceProvider);
    final notifier = ref.read(createInvoiceProvider.notifier);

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
                  const InvoiceCustomerPicker(),
                  const SizedBox(height: 14),
                  InvoiceMetaCard(
                    invoiceDate: state.invoiceDate,
                    notesController: _notesCtrl,
                    onDateChanged: (d) => notifier.setDate(d),
                    onNotesChanged: (n) => notifier.setNotes(n),
                  ),
                  const SizedBox(height: 14),
                  InvoiceLineItemsCard(
                    state: state,
                    onAddItem: () => notifier.addItem(),
                    onOpenStockPicker: _openStockPicker,
                    onUpdateItem: (i, item) => notifier.updateItem(i, item),
                    onRemoveItem: (i) => notifier.removeItem(i),
                  ),
                  const SizedBox(height: 100), // padding for sticky footer
                ],
              ),
            ),
            InvoiceTotalsFooter(
              breakdown: state.gstBreakdown,
              isSubmitting: state.isSubmitting,
              onSubmit: _submit,
              discount: state.discount,
              onDiscountChanged: (v) =>
                  ref.read(createInvoiceProvider.notifier).setDiscount(v),
            ),
          ],
        ),
      ),
    );
  }
}
