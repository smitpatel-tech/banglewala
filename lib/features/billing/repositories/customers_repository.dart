import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/supabase_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../models/customer_model.dart';

// ── Repository Provider ───────────────────────────────────────────────────────

final customersRepositoryProvider =
    Provider<CustomersRepository>((ref) => CustomersRepository());

// ── Repository ────────────────────────────────────────────────────────────────

class CustomersRepository {
  /// Fetches customers with optional search and filter.
  ///
  /// [search] — matches business_name or gstin (case-insensitive).
  /// [filter] — 'outstanding' keeps only customers with balance_due > 0,
  ///            'gst_registered' filters by is_gst_registered = true,
  ///            any other value = no filter.
  Future<List<CustomerModel>> fetchCustomers({
    String? search,
    String? filter,
  }) async {
    var query = SupabaseService.client
        .from(SupabaseConstants.customersTable)
        .select();

    if (filter == 'gst_registered') {
      query = query.eq('is_gst_registered', true);
    }

    if (search != null && search.isNotEmpty) {
      query = query.or(
        'business_name.ilike.%$search%,gstin.ilike.%$search%',
      );
    }

    final response =
        await query.order('business_name', ascending: true);

    var customers = (response as List<dynamic>)
        .map((e) => CustomerModel.fromJson(e as Map<String, dynamic>))
        .toList();

    // For 'outstanding' filter: keep only customers with balance_due > 0
    if (filter == 'outstanding') {
      final outstanding = await SupabaseService.client
          .from(SupabaseConstants.invoicesTable)
          .select('customer_id')
          .gt('balance_due', 0);

      final ids = (outstanding as List<dynamic>)
          .map((e) => e['customer_id'] as String)
          .toSet();

      customers = customers.where((c) => ids.contains(c.id)).toList();
    }

    return customers;
  }

  /// Fetches a single customer by [id].
  Future<CustomerModel> getCustomer(String id) async {
    final response = await SupabaseService.client
        .from(SupabaseConstants.customersTable)
        .select()
        .eq('id', id)
        .single();

    return CustomerModel.fromJson(response);
  }

  /// Inserts a new customer.  Sets created_by to the current user's UID.
  Future<CustomerModel> addCustomer(Map<String, dynamic> data) async {
    final payload = {
      ...data,
      'created_by': SupabaseService.currentUser?.id,
    };

    final response = await SupabaseService.client
        .from(SupabaseConstants.customersTable)
        .insert(payload)
        .select()
        .single();

    return CustomerModel.fromJson(response);
  }

  /// Updates an existing customer.  Stamps updated_at automatically.
  Future<CustomerModel> updateCustomer(
      String id, Map<String, dynamic> data) async {
    final payload = {
      ...data,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    final response = await SupabaseService.client
        .from(SupabaseConstants.customersTable)
        .update(payload)
        .eq('id', id)
        .select()
        .single();

    return CustomerModel.fromJson(response);
  }

  /// Deletes a customer.  Throws if the customer has any existing invoices.
  Future<void> deleteCustomer(String id) async {
    final invoices = await SupabaseService.client
        .from(SupabaseConstants.invoicesTable)
        .select('id')
        .eq('customer_id', id)
        .limit(1);

    if ((invoices as List).isNotEmpty) {
      throw Exception(
        'Cannot delete customer: they have existing invoices. '
        'Cancel or delete those invoices first.',
      );
    }

    await SupabaseService.client
        .from(SupabaseConstants.customersTable)
        .delete()
        .eq('id', id);
  }

  /// Returns the sum of balance_due across all invoices for [id].
  Future<double> getCustomerOutstanding(String id) async {
    final response = await SupabaseService.client
        .from(SupabaseConstants.invoicesTable)
        .select('balance_due')
        .eq('customer_id', id)
        .gt('balance_due', 0);

    return (response as List<dynamic>).fold<double>(
      0.0,
      (sum, e) => sum + (double.tryParse(e['balance_due'].toString()) ?? 0.0),
    );
  }
}

// ── Simple String State Notifiers (Riverpod 3.x pattern) ─────────────────────

class _StringNotifier extends Notifier<String> {
  final String _initial;
  _StringNotifier(this._initial);

  @override
  String build() => _initial;

  void update(String v) => state = v;
  void clear() => state = _initial;
}


final customerSearchQueryProvider =
    NotifierProvider<_StringNotifier, String>(() => _StringNotifier(''));

/// Values: 'all', 'outstanding', 'gst_registered'
final customerFilterProvider =
    NotifierProvider<_StringNotifier, String>(() => _StringNotifier('all'));

// ── AsyncNotifierProvider ─────────────────────────────────────────────────────

final customersProvider =
    AsyncNotifierProvider<CustomersNotifier, List<CustomerModel>>(
  CustomersNotifier.new,
);

class CustomersNotifier extends AsyncNotifier<List<CustomerModel>> {
  late final CustomersRepository _repo;

  @override
  Future<List<CustomerModel>> build() async {
    _repo = ref.read(customersRepositoryProvider);
    final search = ref.watch(customerSearchQueryProvider);
    final filter = ref.watch(customerFilterProvider);

    return _repo.fetchCustomers(
      search: search.isEmpty ? null : search,
      filter: filter == 'all' ? null : filter,
    );
  }

  /// Forces a full remote refresh.
  Future<void> refresh() async {
    state = const AsyncLoading();
    final search = ref.read(customerSearchQueryProvider);
    final filter = ref.read(customerFilterProvider);
    state = await AsyncValue.guard(
      () => _repo.fetchCustomers(
        search: search.isEmpty ? null : search,
        filter: filter == 'all' ? null : filter,
      ),
    );
  }

  /// Adds a customer and prepends it to the current state.
  Future<void> addCustomer(Map<String, dynamic> data) async {
    final created = await _repo.addCustomer(data);
    final current = state.value ?? [];
    state = AsyncData([created, ...current]);
  }

  /// Updates a customer and refreshes the matching entry in state.
  Future<void> updateCustomer(String id, Map<String, dynamic> data) async {
    final updated = await _repo.updateCustomer(id, data);
    final current = state.value ?? [];
    state = AsyncData(
      current.map((c) => c.id == id ? updated : c).toList(),
    );
  }

  /// Deletes a customer and removes it from state.
  Future<void> deleteCustomer(String id) async {
    await _repo.deleteCustomer(id);
    final current = state.value ?? [];
    state = AsyncData(current.where((c) => c.id != id).toList());
  }
}
