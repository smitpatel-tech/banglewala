import 'package:flutter_dotenv/flutter_dotenv.dart';

class SupabaseConstants {
  SupabaseConstants._();

  /// Supabase project URL — loaded from the `.env` asset at startup.
  static String get supabaseUrl =>
      dotenv.env['SUPABASE_URL'] ??
      (throw StateError('SUPABASE_URL not found in .env'));

  /// Supabase anonymous key — loaded from the `.env` asset at startup.
  static String get supabaseAnonKey =>
      dotenv.env['SUPABASE_ANON_KEY'] ??
      (throw StateError('SUPABASE_ANON_KEY not found in .env'));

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

