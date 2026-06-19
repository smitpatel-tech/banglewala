import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/supabase_service.dart';
import '../models/customer_model.dart';
import '../models/invoice_item_model.dart';
import '../models/invoice_model.dart';
import '../repositories/invoices_repository.dart';
import '../utils/gst_calculator.dart';
import '../../../core/utils/error_formatter.dart';


// ── State ─────────────────────────────────────────────────────────────────────

class CreateInvoiceState {
  final CustomerModel? selectedCustomer;
  final DateTime invoiceDate;
  final String notes;
  final List<InvoiceItemModel> items;
  final double discount;       // flat discount before GST
  final bool isSubmitting;
  final String? error;

  const CreateInvoiceState({
    this.selectedCustomer,
    required this.invoiceDate,
    required this.notes,
    required this.items,
    this.discount = 0,
    required this.isSubmitting,
    this.error,
  });

  // ── Computed getters ──────────────────────────────────────────────────────

  /// Sum of each item's taxable amount.
  double get subtotal =>
      items.fold(0.0, (sum, item) => sum + item.taxableAmount);

  /// True when the customer is outside Gujarat (interstate supply).
  bool get isInterstate => selectedCustomer?.isGujaratCustomer == false;

  /// Full GST breakdown (CGST/SGST or IGST depending on supply type).
  GstBreakdown get gstBreakdown => GstCalculator.calculate(
        subtotal: subtotal,
        isInterstate: isInterstate,
        discount: discount,
      );

  /// Grand total including all taxes.
  double get grandTotal => gstBreakdown.grandTotal;

  /// Whether the invoice form is ready to be submitted.
  bool get isValid =>
      selectedCustomer != null &&
      items.isNotEmpty &&
      items.every(
        (item) =>
            item.quantity > 0 &&
            item.rate > 0 &&
            item.description.isNotEmpty,
      );

  // ── Constructors ──────────────────────────────────────────────────────────

  static CreateInvoiceState initial() => CreateInvoiceState(
        invoiceDate: DateTime.now(),
        notes: '',
        items: const [],
        discount: 0,
        isSubmitting: false,
      );

  CreateInvoiceState copyWith({
    CustomerModel? selectedCustomer,
    bool clearCustomer = false,
    DateTime? invoiceDate,
    String? notes,
    List<InvoiceItemModel>? items,
    double? discount,
    bool? isSubmitting,
    String? error,
    bool clearError = false,
  }) {
    return CreateInvoiceState(
      selectedCustomer:
          clearCustomer ? null : (selectedCustomer ?? this.selectedCustomer),
      invoiceDate: invoiceDate ?? this.invoiceDate,
      notes: notes ?? this.notes,
      items: items ?? this.items,
      discount: discount ?? this.discount,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

/// Manages the live invoice creation state.
/// Using [Notifier] (synchronous, non-async) with autoDispose so the form
/// clears itself when the user leaves the screen.
class CreateInvoiceNotifier extends Notifier<CreateInvoiceState> {
  @override
  CreateInvoiceState build() => CreateInvoiceState.initial();

  InvoicesRepository get _repo => ref.read(invoicesRepositoryProvider);

  // ── Field setters ─────────────────────────────────────────────────────────

  void setCustomer(CustomerModel? customer) {
    if (customer == null) {
      state = state.copyWith(clearCustomer: true);
    } else {
      state = state.copyWith(selectedCustomer: customer);
    }
  }

  void setDate(DateTime date) => state = state.copyWith(invoiceDate: date);

  void setNotes(String notes) => state = state.copyWith(notes: notes);

  void setDiscount(double discount) =>
      state = state.copyWith(discount: discount.clamp(0, state.subtotal));

  // ── Item management ───────────────────────────────────────────────────────

  void addItem() {
    final newItems = [
      ...state.items,
      InvoiceItemModel.draft(sortOrder: state.items.length),
    ];
    state = state.copyWith(items: newItems);
  }

  void addSpecificItem(InvoiceItemModel item) {
    final newItems = [
      ...state.items,
      item.copyWith(sortOrder: state.items.length),
    ];
    state = state.copyWith(items: newItems);
  }

  void removeItem(int index) {
    final newItems = [...state.items]..removeAt(index);
    state = state.copyWith(items: newItems);
  }

  void updateItem(int index, InvoiceItemModel item) {
    final newItems = [...state.items]..[index] = item;
    state = state.copyWith(items: newItems);
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  void reset() => state = CreateInvoiceState.initial();

  // ── Submit ────────────────────────────────────────────────────────────────

  /// Validates the form, builds payload maps, and calls the repository.
  /// Returns the created [InvoiceModel] on success, or null on failure
  /// (the error is stored in [state.error]).
  Future<InvoiceModel?> submit() async {
    if (!state.isValid) return null;

    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final breakdown = state.gstBreakdown;

      final invoiceData = <String, dynamic>{
        'customer_id': state.selectedCustomer!.id,
        'date': state.invoiceDate.toIso8601String().substring(0, 10),
        'subtotal': breakdown.taxableValue,   // taxable value after discount
        'discount': state.discount,
        'cgst_amount': breakdown.cgst,
        'sgst_amount': breakdown.sgst,
        'igst_amount': breakdown.igst,
        'total': breakdown.grandTotal,
        'is_intrastate': !state.isInterstate, // DB uses is_intrastate
        'notes': state.notes.isEmpty ? null : state.notes,
        'status': 'active',
        'created_by': SupabaseService.currentUser?.id,
      };

      final itemsData = state.items.asMap().entries.map((e) {
        return <String, dynamic>{
          ...e.value.toJson(),
          'sort_order': e.key,
        };
      }).toList();

      final invoice = await _repo.createInvoice(invoiceData, itemsData);

      state = state.copyWith(isSubmitting: false);

      // Invalidate dependent providers so they re-fetch fresh data
      ref.invalidate(invoicesProvider);
      ref.invalidate(billingDashboardStatsProvider);

      return invoice;
    } catch (e) {
      state = state.copyWith(isSubmitting: false, error: formatNetworkError(e));
      return null;
    }
  }
}

// ── Provider ──────────────────────────────────────────────────────────────────

/// Auto-disposed so the form state is cleared when the user leaves the screen.
final createInvoiceProvider =
    NotifierProvider.autoDispose<CreateInvoiceNotifier, CreateInvoiceState>(
  CreateInvoiceNotifier.new,
);
