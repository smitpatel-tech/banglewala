class SupabaseConstants {
  SupabaseConstants._();

  static const String supabaseUrl = 'https://vwxatsubhqcztckxfevw.supabase.co';
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZ3eGF0c3ViaHFjenRja3hmZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjI0NDEsImV4cCI6MjA5NDQ5ODQ0MX0.9LwS72Xw-rqo2qv2mX5lrlC3DBRedM84wOUjzQ8N5pk';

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
