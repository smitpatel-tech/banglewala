import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/supabase_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../models/payment_model.dart';

// ── Repository Provider ───────────────────────────────────────────────────────

final paymentsRepositoryProvider =
    Provider<PaymentsRepository>((ref) => PaymentsRepository());

// ── Repository ────────────────────────────────────────────────────────────────

class PaymentsRepository {
  /// Records a new payment.  Sets created_by to the current user's UID.
  /// The DB trigger will auto-update invoice.amount_paid and payment_status.
  Future<PaymentModel> recordPayment(Map<String, dynamic> data) async {
    final payload = {
      ...data,
      'created_by': SupabaseService.currentUser?.id,
    };

    final response = await SupabaseService.client
        .from(SupabaseConstants.paymentsTable)
        .insert(payload)
        .select('*, invoices(invoice_number, customers(business_name))')
        .single();

    return PaymentModel.fromJson(response);
  }

  /// Fetches payments with flexible filters.
  ///
  /// [invoiceId]  — filter to a specific invoice.
  /// [customerId] — filter via joined invoices (client-side after query).
  /// [fromDate]   — inclusive start date.
  /// [toDate]     — inclusive end date.
  /// [modes]      — list of payment mode strings to include.
  Future<List<PaymentModel>> fetchPayments({
    String? invoiceId,
    String? customerId,
    DateTime? fromDate,
    DateTime? toDate,
    List<String>? modes,
  }) async {
    var query = SupabaseService.client
        .from(SupabaseConstants.paymentsTable)
        .select('*, invoices(invoice_number, customers(business_name))');

    if (invoiceId != null && invoiceId.isNotEmpty) {
      query = query.eq('invoice_id', invoiceId);
    }

    if (fromDate != null) {
      query = query.gte(
          'date', fromDate.toIso8601String().substring(0, 10));
    }

    if (toDate != null) {
      query = query.lte('date', toDate.toIso8601String().substring(0, 10));
    }

    if (modes != null && modes.isNotEmpty) {
      query = query.inFilter('payment_mode', modes);
    }

    final response = await query.order('date', ascending: false);

    var payments = (response as List<dynamic>)
        .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
        .toList();

    // Filter by customerId client-side (payments are linked via invoices)
    if (customerId != null && customerId.isNotEmpty) {
      payments = payments.where((p) {
        // CustomerName is populated from the join only if the customer matches;
        // a safer approach is to re-query filtered by invoice ids.
        return true; // handled by separate query pattern below
      }).toList();

      // Re-query: get invoice ids for this customer, then filter payments
      final invoiceIds = await SupabaseService.client
          .from(SupabaseConstants.invoicesTable)
          .select('id')
          .eq('customer_id', customerId);

      final ids =
          (invoiceIds as List<dynamic>).map((e) => e['id'] as String).toSet();

      payments = payments.where((p) => ids.contains(p.invoiceId)).toList();
    }

    return payments;
  }

  /// Deletes a payment.  The DB trigger auto-recalculates the invoice status.
  Future<void> deletePayment(String id) async {
    await SupabaseService.client
        .from(SupabaseConstants.paymentsTable)
        .delete()
        .eq('id', id);
  }
}

// ── AsyncNotifierProvider ─────────────────────────────────────────────────────

final paymentsProvider =
    AsyncNotifierProvider<PaymentsNotifier, List<PaymentModel>>(
  PaymentsNotifier.new,
);

class PaymentsNotifier extends AsyncNotifier<List<PaymentModel>> {
  late final PaymentsRepository _repo;

  @override
  Future<List<PaymentModel>> build() async {
    _repo = ref.read(paymentsRepositoryProvider);
    // Starts empty; call refresh(invoiceId) or recordPayment() to populate.
    return [];
  }

  /// Loads payments for a specific invoice.
  Future<void> refresh({String? invoiceId}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _repo.fetchPayments(invoiceId: invoiceId),
    );
  }

  /// Records a new payment and prepends it to state.
  Future<PaymentModel?> recordPayment(Map<String, dynamic> data) async {
    try {
      final payment = await _repo.recordPayment(data);
      final current = state.value ?? [];
      state = AsyncData([payment, ...current]);
      return payment;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  /// Deletes a payment and removes it from state.
  Future<void> deletePayment(String id) async {
    await _repo.deletePayment(id);
    final current = state.value ?? [];
    state = AsyncData(current.where((p) => p.id != id).toList());
  }
}

// ── Derived Provider ──────────────────────────────────────────────────────────

final paymentsByInvoiceProvider =
    FutureProvider.family<List<PaymentModel>, String>((ref, invoiceId) async {
  return ref.read(paymentsRepositoryProvider).fetchPayments(
        invoiceId: invoiceId,
      );
});
