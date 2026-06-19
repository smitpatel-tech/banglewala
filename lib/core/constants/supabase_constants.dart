class SupabaseConstants {
  SupabaseConstants._();

  // ── Compile-time secrets (injected via --dart-define, never bundled as assets)

  /// Supabase project URL.
  /// Injected at build time: --dart-define=SUPABASE_URL=https://xxx.supabase.co
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Supabase anonymous key.
  /// Injected at build time: --dart-define=SUPABASE_ANON_KEY=eyJ...
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Call once at app startup (before Supabase.initialize) to catch
  /// a missing --dart-define early rather than with a cryptic network error.
  static void assertConfigured() {
    assert(
      supabaseUrl.isNotEmpty,
      'SUPABASE_URL is empty. '
      'Pass --dart-define=SUPABASE_URL=<url> when building.',
    );
    assert(
      supabaseAnonKey.isNotEmpty,
      'SUPABASE_ANON_KEY is empty. '
      'Pass --dart-define=SUPABASE_ANON_KEY=<key> when building.',
    );
    if (supabaseUrl.isEmpty) {
      throw StateError(
        'SUPABASE_URL is not configured. '
        'Pass --dart-define=SUPABASE_URL=<url> when building.',
      );
    }
    if (supabaseAnonKey.isEmpty) {
      throw StateError(
        'SUPABASE_ANON_KEY is not configured. '
        'Pass --dart-define=SUPABASE_ANON_KEY=<key> when building.',
      );
    }
  }

  // Table names
  static const String profilesTable = 'profiles';
  static const String metalPurchasesTable = 'metal_purchases';
  static const String workersTable = 'workers';
  static const String karigarMetalGivenTable = 'karigar_metal_given';
  static const String stageTransactionsTable = 'stage_transactions';
  static const String monthlySettlementsTable = 'monthly_settlements';
  static const String designsTable = 'designs';
  static const String inventoryStockTable = 'inventory_stock';
  static const String boxTypesTable = 'box_types';
  static const String boxStockTable = 'box_stock';
  static const String packagingRecordsTable = 'packaging_records';
  static const String packagingTypesTable = 'packaging_types';
  static const String batchPackagingEntriesTable = 'batch_packaging_entries';
  static const String scrapLogTable = 'scrap_log';
  static const String customersTable = 'customers';
  static const String invoicesTable = 'invoices';
  static const String invoiceItemsTable = 'invoice_items';
  static const String paymentsTable = 'payments';
  static const String businessSettingsTable = 'business_settings';
  static const String manualStockEntriesTable = 'manual_stock_entries';

  // Storage
  static const String designPhotosBucket = 'design-photos';
  static const String businessLogosBucket = 'business-logos';

  // Billing Views
  static const String invoiceDashboardStatsView = 'invoice_dashboard_stats';
  static const String invoicesOutstandingView   = 'invoices_outstanding';
}

