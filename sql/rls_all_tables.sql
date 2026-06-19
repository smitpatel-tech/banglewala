-- =============================================================================
-- rls_all_tables.sql
-- BangleERP — Row Level Security for all application tables
-- =============================================================================
-- Role model:
--   owner   → full access to ALL four screens: Dashboard, Manufacturing,
--              Inventory, Billing
--   manager → access to Manufacturing + Inventory screens ONLY
--             (no billing / customer / financial data)
--
-- Run this ONCE in the Supabase SQL Editor.
-- Re-running is safe — every DROP IF EXISTS / CREATE IF NOT EXISTS is idempotent.
--
-- PREREQUISITE: The `profiles` table must already exist with a `role` column
-- that stores 'owner' or 'manager' per user.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- HELPER: A fast, inlined role check.
-- Using a helper function means the role lookup only happens once per query
-- instead of being correlated for every row.
-- ---------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION is_owner()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM profiles
    WHERE profiles.id   = auth.uid()
      AND profiles.role = 'owner'
  );
$$;

CREATE OR REPLACE FUNCTION is_manager()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM profiles
    WHERE profiles.id   = auth.uid()
      AND profiles.role = 'manager'
  );
$$;

CREATE OR REPLACE FUNCTION is_owner_or_manager()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM profiles
    WHERE profiles.id   = auth.uid()
      AND profiles.role IN ('owner', 'manager')
  );
$$;

-- =============================================================================
-- 1. PROFILES TABLE
-- =============================================================================
-- Every authenticated user can read their own profile.
-- Only an owner can update profiles (e.g. change another user's role).

ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "profiles_select_own"    ON profiles;
DROP POLICY IF EXISTS "profiles_update_owner"  ON profiles;
DROP POLICY IF EXISTS "profiles_insert_owner"  ON profiles;

-- Any authenticated user can read their own profile
CREATE POLICY "profiles_select_own" ON profiles
  FOR SELECT
  USING (id = auth.uid() OR is_owner());

-- Only owner can create / update profiles (e.g. onboarding a manager)
CREATE POLICY "profiles_insert_owner" ON profiles
  FOR INSERT
  WITH CHECK (is_owner());

CREATE POLICY "profiles_update_owner" ON profiles
  FOR UPDATE
  USING     (is_owner())
  WITH CHECK(is_owner());

-- =============================================================================
-- 2. MANUFACTURING TABLES  (owner + manager)
-- =============================================================================
-- Tables: metal_purchases, workers, karigar_metal_given,
--         stage_transactions, monthly_settlements,
--         designs, scrap_log, batch_sequence

-- ── metal_purchases ─────────────────────────────────────────────────────────
ALTER TABLE metal_purchases ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "metal_purchases_select" ON metal_purchases;
DROP POLICY IF EXISTS "metal_purchases_write"  ON metal_purchases;

CREATE POLICY "metal_purchases_select" ON metal_purchases
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "metal_purchases_write" ON metal_purchases
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── workers ──────────────────────────────────────────────────────────────────
ALTER TABLE workers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "workers_select" ON workers;
DROP POLICY IF EXISTS "workers_write"  ON workers;

CREATE POLICY "workers_select" ON workers
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "workers_write" ON workers
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── karigar_metal_given ──────────────────────────────────────────────────────
ALTER TABLE karigar_metal_given ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "karigar_metal_given_select" ON karigar_metal_given;
DROP POLICY IF EXISTS "karigar_metal_given_write"  ON karigar_metal_given;

CREATE POLICY "karigar_metal_given_select" ON karigar_metal_given
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "karigar_metal_given_write" ON karigar_metal_given
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── stage_transactions ───────────────────────────────────────────────────────
ALTER TABLE stage_transactions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "stage_transactions_select" ON stage_transactions;
DROP POLICY IF EXISTS "stage_transactions_write"  ON stage_transactions;

CREATE POLICY "stage_transactions_select" ON stage_transactions
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "stage_transactions_write" ON stage_transactions
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── monthly_settlements ──────────────────────────────────────────────────────
ALTER TABLE monthly_settlements ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "monthly_settlements_select" ON monthly_settlements;
DROP POLICY IF EXISTS "monthly_settlements_write"  ON monthly_settlements;

CREATE POLICY "monthly_settlements_select" ON monthly_settlements
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "monthly_settlements_write" ON monthly_settlements
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── scrap_log ────────────────────────────────────────────────────────────────
ALTER TABLE scrap_log ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "scrap_log_select" ON scrap_log;
DROP POLICY IF EXISTS "scrap_log_write"  ON scrap_log;

CREATE POLICY "scrap_log_select" ON scrap_log
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "scrap_log_write" ON scrap_log
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── batch_sequence ───────────────────────────────────────────────────────────
-- Guarded: this table is created by batch_number_migration.sql.
-- If that migration has not been run yet, this block is silently skipped.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'batch_sequence'
  ) THEN
    ALTER TABLE public.batch_sequence ENABLE ROW LEVEL SECURITY;

    DROP POLICY IF EXISTS "batch_sequence_select" ON public.batch_sequence;
    DROP POLICY IF EXISTS "batch_sequence_write"  ON public.batch_sequence;

    CREATE POLICY "batch_sequence_select" ON public.batch_sequence
      FOR SELECT
      USING (is_owner_or_manager());

    CREATE POLICY "batch_sequence_write" ON public.batch_sequence
      FOR ALL
      USING     (is_owner_or_manager())
      WITH CHECK(is_owner_or_manager());
  ELSE
    RAISE NOTICE 'Skipping batch_sequence RLS — table does not exist yet. Run batch_number_migration.sql first, then re-run this script.';
  END IF;
END;
$$;

-- =============================================================================
-- 3. INVENTORY TABLES  (owner + manager)
-- =============================================================================
-- Tables: designs, inventory_stock, box_types, box_stock,
--         packaging_records, packaging_types, batchPackagingEntries,
--         manual_stock_entries, manual_stock_sales

-- ── designs ──────────────────────────────────────────────────────────────────
ALTER TABLE designs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "designs_select" ON designs;
DROP POLICY IF EXISTS "designs_write"  ON designs;

CREATE POLICY "designs_select" ON designs
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "designs_write" ON designs
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── inventory_stock ──────────────────────────────────────────────────────────
ALTER TABLE inventory_stock ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "inventory_stock_select" ON inventory_stock;
DROP POLICY IF EXISTS "inventory_stock_write"  ON inventory_stock;

CREATE POLICY "inventory_stock_select" ON inventory_stock
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "inventory_stock_write" ON inventory_stock
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── box_types ────────────────────────────────────────────────────────────────
ALTER TABLE box_types ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "box_types_select" ON box_types;
DROP POLICY IF EXISTS "box_types_write"  ON box_types;

CREATE POLICY "box_types_select" ON box_types
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "box_types_write" ON box_types
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── box_stock ────────────────────────────────────────────────────────────────
ALTER TABLE box_stock ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "box_stock_select" ON box_stock;
DROP POLICY IF EXISTS "box_stock_write"  ON box_stock;

CREATE POLICY "box_stock_select" ON box_stock
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "box_stock_write" ON box_stock
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── packaging_records ────────────────────────────────────────────────────────
ALTER TABLE packaging_records ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "packaging_records_select" ON packaging_records;
DROP POLICY IF EXISTS "packaging_records_write"  ON packaging_records;

CREATE POLICY "packaging_records_select" ON packaging_records
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "packaging_records_write" ON packaging_records
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── packaging_types ──────────────────────────────────────────────────────────
ALTER TABLE packaging_types ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "packaging_types_select" ON packaging_types;
DROP POLICY IF EXISTS "packaging_types_write"  ON packaging_types;

CREATE POLICY "packaging_types_select" ON packaging_types
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "packaging_types_write" ON packaging_types
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── batch_packaging_entries ──────────────────────────────────────────────────
ALTER TABLE batch_packaging_entries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "batch_packaging_entries_select" ON batch_packaging_entries;
DROP POLICY IF EXISTS "batch_packaging_entries_write"  ON batch_packaging_entries;

CREATE POLICY "batch_packaging_entries_select" ON batch_packaging_entries
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "batch_packaging_entries_write" ON batch_packaging_entries
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── manual_stock_entries ─────────────────────────────────────────────────────
ALTER TABLE manual_stock_entries ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "manual_stock_entries_select" ON manual_stock_entries;
DROP POLICY IF EXISTS "manual_stock_entries_write"  ON manual_stock_entries;

CREATE POLICY "manual_stock_entries_select" ON manual_stock_entries
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "manual_stock_entries_write" ON manual_stock_entries
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- ── manual_stock_sales ───────────────────────────────────────────────────────
ALTER TABLE manual_stock_sales ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "manual_stock_sales_select" ON manual_stock_sales;
DROP POLICY IF EXISTS "manual_stock_sales_write"  ON manual_stock_sales;

CREATE POLICY "manual_stock_sales_select" ON manual_stock_sales
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "manual_stock_sales_write" ON manual_stock_sales
  FOR ALL
  USING     (is_owner_or_manager())
  WITH CHECK(is_owner_or_manager());

-- =============================================================================
-- 4. BILLING TABLES  (owner only — managers CANNOT access)
-- =============================================================================
-- Tables: customers, invoices, invoice_items, payments,
--         business_settings, batch_sales

-- ── customers ────────────────────────────────────────────────────────────────
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "owner_all_customers"    ON customers;
DROP POLICY IF EXISTS "customers_select"       ON customers;
DROP POLICY IF EXISTS "customers_write"        ON customers;

CREATE POLICY "customers_select" ON customers
  FOR SELECT
  USING (is_owner());

CREATE POLICY "customers_write" ON customers
  FOR ALL
  USING     (is_owner())
  WITH CHECK(is_owner());

-- ── invoices ─────────────────────────────────────────────────────────────────
ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "owner_all_invoices"     ON invoices;
DROP POLICY IF EXISTS "owners_manage_invoices" ON invoices;
DROP POLICY IF EXISTS "invoices_select"        ON invoices;
DROP POLICY IF EXISTS "invoices_write"         ON invoices;

CREATE POLICY "invoices_select" ON invoices
  FOR SELECT
  USING (is_owner());

CREATE POLICY "invoices_write" ON invoices
  FOR ALL
  USING     (is_owner())
  WITH CHECK(is_owner());

-- ── invoice_items ────────────────────────────────────────────────────────────
ALTER TABLE invoice_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "owner_all_invoice_items"     ON invoice_items;
DROP POLICY IF EXISTS "owners_manage_invoice_items" ON invoice_items;
DROP POLICY IF EXISTS "invoice_items_select"        ON invoice_items;
DROP POLICY IF EXISTS "invoice_items_write"         ON invoice_items;

CREATE POLICY "invoice_items_select" ON invoice_items
  FOR SELECT
  USING (is_owner());

CREATE POLICY "invoice_items_write" ON invoice_items
  FOR ALL
  USING     (is_owner())
  WITH CHECK(is_owner());

-- ── payments ─────────────────────────────────────────────────────────────────
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "owner_all_payments"     ON payments;
DROP POLICY IF EXISTS "owners_manage_payments" ON payments;
DROP POLICY IF EXISTS "payments_select"        ON payments;
DROP POLICY IF EXISTS "payments_write"         ON payments;

CREATE POLICY "payments_select" ON payments
  FOR SELECT
  USING (is_owner());

CREATE POLICY "payments_write" ON payments
  FOR ALL
  USING     (is_owner())
  WITH CHECK(is_owner());

-- ── business_settings ────────────────────────────────────────────────────────
ALTER TABLE business_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "business_settings_select" ON business_settings;
DROP POLICY IF EXISTS "business_settings_write"  ON business_settings;

-- Managers can read business_settings (for display name etc.) but not write
CREATE POLICY "business_settings_select" ON business_settings
  FOR SELECT
  USING (is_owner_or_manager());

CREATE POLICY "business_settings_write" ON business_settings
  FOR ALL
  USING     (is_owner())
  WITH CHECK(is_owner());

-- ── batch_sales ──────────────────────────────────────────────────────────────
ALTER TABLE batch_sales ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "batch_sales_select" ON batch_sales;
DROP POLICY IF EXISTS "batch_sales_write"  ON batch_sales;

CREATE POLICY "batch_sales_select" ON batch_sales
  FOR SELECT
  USING (is_owner());

CREATE POLICY "batch_sales_write" ON batch_sales
  FOR ALL
  USING     (is_owner())
  WITH CHECK(is_owner());

-- =============================================================================
-- 5. GRANT EXECUTE on helper functions to authenticated users
-- =============================================================================

GRANT EXECUTE ON FUNCTION is_owner()            TO authenticated;
GRANT EXECUTE ON FUNCTION is_manager()          TO authenticated;
GRANT EXECUTE ON FUNCTION is_owner_or_manager() TO authenticated;

-- =============================================================================
-- VERIFICATION QUERIES — run these after to confirm policies are in place
-- =============================================================================
-- SELECT schemaname, tablename, rowsecurity
--   FROM pg_tables
--  WHERE schemaname = 'public'
--  ORDER BY tablename;
--
-- SELECT tablename, policyname, permissive, roles, cmd
--   FROM pg_policies
--  WHERE schemaname = 'public'
--  ORDER BY tablename, policyname;
-- =============================================================================
