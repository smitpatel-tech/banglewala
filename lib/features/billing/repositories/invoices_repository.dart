import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/supabase_constants.dart';
import '../../../core/services/supabase_service.dart';
import '../models/invoice_model.dart';

// ── Repository Provider ───────────────────────────────────────────────────────

final invoicesRepositoryProvider =
    Provider<InvoicesRepository>((ref) => InvoicesRepository());

// ── Repository ────────────────────────────────────────────────────────────────

class InvoicesRepository {
  /// Fetches invoices with optional status filter, search, and sort.
  ///
  /// [status]  — null = all active, or 'pending' / 'partial' / 'paid'.
  /// [search]  — matches invoice_number.
  /// [sort]    — 'date_desc' | 'date_asc' | 'amount_desc' | 'amount_asc'.
  Future<List<InvoiceModel>> fetchInvoices({
    String? status,
    String? search,
    String sort = 'date_desc',
  }) async {
    final client = SupabaseService.client;

    // Build base query (can't re-assign after order due to type narrowing)
    final bool ascending;
    final String orderColumn;

    switch (sort) {
      case 'date_asc':
        orderColumn = 'date';
        ascending = true;
        break;
      case 'amount_desc':
        orderColumn = 'total';
        ascending = false;
        break;
      case 'amount_asc':
        orderColumn = 'total';
        ascending = true;
        break;
      case 'date_desc':
      default:
        orderColumn = 'date';
        ascending = false;
        break;
    }

    var query = client
        .from(SupabaseConstants.invoicesTable)
        .select('*, customers(business_name, gstin, state, address_line1, city)')
        .eq('status', 'active');

    if (status != null && status.isNotEmpty) {
      query = query.eq('payment_status', status);
    }

    if (search != null && search.isNotEmpty) {
      query = query.ilike('invoice_number', '%$search%');
    }

    final response =
        await query.order(orderColumn, ascending: ascending);

    return (response as List<dynamic>)
        .map((e) => InvoiceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Fetches a single invoice with full detail: items (joined to designs) and
  /// payments.
  Future<InvoiceModel> getInvoice(String id) async {
    final response = await SupabaseService.client
        .from(SupabaseConstants.invoicesTable)
        .select(
          '*, '
          'customers(business_name, gstin, state, address_line1, city, pincode), '
          'invoice_items(*, designs(name_en, design_number, photo_url)), '
          'payments(*)',
        )
        .eq('id', id)
        .single();

    final data = Map<String, dynamic>.from(response);

    // Sort items by sort_order
    if (data['invoice_items'] is List) {
      final items = List<dynamic>.from(data['invoice_items'] as List);
      items.sort(
        (a, b) =>
            ((a['sort_order'] as int?) ?? 0)
                .compareTo((b['sort_order'] as int?) ?? 0),
      );
      data['invoice_items'] = items;
    }

    // Sort payments by date desc
    if (data['payments'] is List) {
      final payments = List<dynamic>.from(data['payments'] as List);
      payments.sort(
        (a, b) => (b['date'] as String).compareTo(a['date'] as String),
      );
      data['payments'] = payments;
    }

    return InvoiceModel.fromJson(data);
  }

  /// Creates an invoice with all its line items atomically.
  ///
  /// Uses the `create_invoice_atomic` PostgreSQL function which wraps
  /// invoice-number generation, invoice insert, and item insert in a single
  /// transaction. If any step fails, nothing is committed — no orphaned invoice
  /// numbers, no invoices without items.
  Future<InvoiceModel> createInvoice(
    Map<String, dynamic> invoiceData,
    List<Map<String, dynamic>> items,
  ) async {
    final client = SupabaseService.client;

    // Prepare items — strip local-only 'id' fields before sending to DB
    final itemsPayload = items.map((item) {
      final p = Map<String, dynamic>.from(item)..remove('id');
      return p;
    }).toList();

    // Single atomic RPC — generates number, inserts invoice and all items
    // in one PostgreSQL transaction. Returns the created invoice row as JSON.
    final result = await client.rpc(
      'create_invoice_atomic',
      params: {
        'p_invoice_data': invoiceData,
        'p_items': itemsPayload,
      },
    );

    if (result == null) {
      throw Exception('create_invoice_atomic returned null.');
    }

    return InvoiceModel.fromJson(result as Map<String, dynamic>);
  }

  /// Updates an invoice and replaces all its line items.
  Future<InvoiceModel> updateInvoice(
    String id,
    Map<String, dynamic> invoiceData,
    List<Map<String, dynamic>> items,
  ) async {
    final payload = <String, dynamic>{
      ...invoiceData,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    final invoiceResponse = await SupabaseService.client
        .from(SupabaseConstants.invoicesTable)
        .update(payload)
        .eq('id', id)
        .select()
        .single();

    // Delete old items, then re-insert new ones
    await SupabaseService.client
        .from(SupabaseConstants.invoiceItemsTable)
        .delete()
        .eq('invoice_id', id);

    if (items.isNotEmpty) {
      final itemPayloads = items.map((item) {
        final p = Map<String, dynamic>.from(item)
          ..remove('id')
          ..['invoice_id'] = id;
        return p;
      }).toList();

      await SupabaseService.client
          .from(SupabaseConstants.invoiceItemsTable)
          .insert(itemPayloads);
    }

    return InvoiceModel.fromJson(invoiceResponse);
  }

  /// Deletes an invoice.  Cascade deletes items and payments via DB FK rules.
  Future<void> deleteInvoice(String id) async {
    await SupabaseService.client
        .from(SupabaseConstants.invoicesTable)
        .delete()
        .eq('id', id);
  }

  /// Queries the `invoice_dashboard_stats` view and returns the first row.
  Future<Map<String, dynamic>> fetchDashboardStats() async {
    final response = await SupabaseService.client
        .from(SupabaseConstants.invoiceDashboardStatsView)
        .select()
        .limit(1)
        .maybeSingle();

    return response ?? {};
  }

  /// Queries the `invoices_outstanding` view.
  ///
  /// [customerId] — optional filter to a specific customer.
  /// [ageFilter]  — 'this_month' | '1_30' | '31_60' | '60_plus'.
  /// [sort]       — 'date_asc' | 'date_desc'.
  Future<List<Map<String, dynamic>>> fetchOutstanding({
    String? customerId,
    String? ageFilter,
    String sort = 'date_asc',
  }) async {
    var query = SupabaseService.client
        .from(SupabaseConstants.invoicesOutstandingView)
        .select();

    if (customerId != null && customerId.isNotEmpty) {
      query = query.eq('customer_id', customerId);
    }

    if (ageFilter != null) {
      switch (ageFilter) {
        case 'this_month':
          final now = DateTime.now();
          final firstDay = DateTime(now.year, now.month, 1)
              .toIso8601String()
              .substring(0, 10);
          query = query.gte('date', firstDay);
          break;
        case '1_30':
          query = query.gte('days_outstanding', 1).lte('days_outstanding', 30);
          break;
        case '31_60':
          query = query.gte('days_outstanding', 31).lte('days_outstanding', 60);
          break;
        case '60_plus':
          query = query.gt('days_outstanding', 60);
          break;
      }
    }

    final response =
        await query.order('date', ascending: sort == 'date_asc');

    return (response as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Returns the last [limit] invoices with customer join, ordered by date desc.
  Future<List<InvoiceModel>> fetchRecentInvoices(int limit) async {
    final response = await SupabaseService.client
        .from(SupabaseConstants.invoicesTable)
        .select(
            '*, customers(business_name, gstin, state, address_line1, city)')
        .eq('status', 'active')
        .order('date', ascending: false)
        .limit(limit);

    return (response as List<dynamic>)
        .map((e) => InvoiceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}

// ── Simple State Notifiers (Riverpod 3.x) ────────────────────────────────────

class _StringNotifier extends Notifier<String> {
  final String _initial;
  _StringNotifier(this._initial);

  @override
  String build() => _initial;

  void update(String v) => state = v;
  void clear() => state = _initial;
}

class _NullableStringNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void update(String? v) => state = v;
  void clear() => state = null;
}

/// null = all statuses, 'pending' | 'partial' | 'paid'
final invoiceStatusFilterProvider =
    NotifierProvider<_NullableStringNotifier, String?>(
        _NullableStringNotifier.new);

final invoiceSortProvider =
    NotifierProvider<_StringNotifier, String>(
        () => _StringNotifier('date_desc'));

final invoiceSearchProvider =
    NotifierProvider<_StringNotifier, String>(() => _StringNotifier(''));

// ── AsyncNotifierProvider ─────────────────────────────────────────────────────

final invoicesProvider =
    AsyncNotifierProvider<InvoicesNotifier, List<InvoiceModel>>(
  InvoicesNotifier.new,
);

class InvoicesNotifier extends AsyncNotifier<List<InvoiceModel>> {
  late final InvoicesRepository _repo;

  @override
  Future<List<InvoiceModel>> build() async {
    _repo = ref.read(invoicesRepositoryProvider);
    final status = ref.watch(invoiceStatusFilterProvider);
    final sort = ref.watch(invoiceSortProvider);
    final search = ref.watch(invoiceSearchProvider);

    return _repo.fetchInvoices(
      status: status,
      search: search.isEmpty ? null : search,
      sort: sort,
    );
  }

  /// Forces a full remote refresh.
  Future<void> refresh() async {
    state = const AsyncLoading();
    final status = ref.read(invoiceStatusFilterProvider);
    final sort = ref.read(invoiceSortProvider);
    final search = ref.read(invoiceSearchProvider);
    state = await AsyncValue.guard(
      () => _repo.fetchInvoices(
        status: status,
        search: search.isEmpty ? null : search,
        sort: sort,
      ),
    );
  }

  /// Creates an invoice and prepends it to the current list.
  Future<InvoiceModel?> createInvoice(
    Map<String, dynamic> invoiceData,
    List<Map<String, dynamic>> items,
  ) async {
    try {
      final created = await _repo.createInvoice(invoiceData, items);
      final current = state.value ?? [];
      state = AsyncData([created, ...current]);
      return created;
    } catch (e, st) {
      state = AsyncError(e, st);
      return null;
    }
  }

  /// Updates an invoice and refreshes the matching entry in state.
  Future<void> updateInvoice(
    String id,
    Map<String, dynamic> invoiceData,
    List<Map<String, dynamic>> items,
  ) async {
    try {
      final updated = await _repo.updateInvoice(id, invoiceData, items);
      final current = state.value ?? [];
      state = AsyncData(
        current.map((inv) => inv.id == id ? updated : inv).toList(),
      );
    } catch (e, st) {
      state = AsyncError(e, st);
    }
  }

  /// Deletes an invoice and removes it from state.
  Future<void> deleteInvoice(String id) async {
    await _repo.deleteInvoice(id);
    final current = state.value ?? [];
    state = AsyncData(current.where((inv) => inv.id != id).toList());
  }
}

// ── Derived / Detail Providers ────────────────────────────────────────────────

final invoiceDetailProvider =
    FutureProvider.family<InvoiceModel, String>((ref, id) async {
  return ref.read(invoicesRepositoryProvider).getInvoice(id);
});

final billingDashboardStatsProvider =
    FutureProvider<Map<String, dynamic>>((ref) async {
  return ref.read(invoicesRepositoryProvider).fetchDashboardStats();
});

final outstandingInvoicesProvider = FutureProvider.family<
    List<Map<String, dynamic>>,
    ({String? customerId, String? ageFilter, String? sort})>(
  (ref, params) async {
    return ref.read(invoicesRepositoryProvider).fetchOutstanding(
          customerId: params.customerId,
          ageFilter: params.ageFilter,
          sort: params.sort ?? 'date_asc',
        );
  },
);
