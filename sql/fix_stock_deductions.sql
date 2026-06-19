-- ==============================================================================
-- FIX: Stock Deductions — Two-Part Migration
-- Run in the Supabase SQL Editor.
--
-- Part A: Fix batch_sales so deleting an invoice auto-removes the deduction
-- Part B: Create manual_stock_sales table (non-destructive) + RPC
-- ==============================================================================

-- ─────────────────────────────────────────────────────────────────────────────
-- PART A: batch_sales → invoices  (ON DELETE CASCADE)
-- The existing batch_sales.invoice_id is a soft FK (no constraint).
-- We add a real FK with CASCADE so that when an invoice is deleted,
-- all its batch_sale rows are automatically deleted too.
-- ─────────────────────────────────────────────────────────────────────────────

-- Step 1: Drop the old soft-reference policy/index if present, then add FK.
-- (If the column already has a FK constraint, this will error. In that case,
--  you can skip this block — the constraint already exists.)
DO $$
BEGIN
  -- Step 0: Remove any orphaned rows whose invoice_id no longer exists in invoices.
  -- These were created when batch_sales had no FK constraint (soft reference).
  DELETE FROM public.batch_sales
  WHERE invoice_id NOT IN (SELECT id FROM public.invoices);

  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints
    WHERE table_name = 'batch_sales'
      AND constraint_type = 'FOREIGN KEY'
      AND constraint_name = 'batch_sales_invoice_id_fkey'
  ) THEN
    ALTER TABLE public.batch_sales
      ADD CONSTRAINT batch_sales_invoice_id_fkey
      FOREIGN KEY (invoice_id)
      REFERENCES public.invoices(id)
      ON DELETE CASCADE;
  END IF;
END
$$;

-- ─────────────────────────────────────────────────────────────────────────────
-- PART B: manual_stock_sales — non-destructive manual stock tracking
-- Previously, selling manual stock would directly update the sizes_jodi JSONB
-- column. Now we instead record a "sale" row. When the invoice is deleted,
-- the sale row evaporates and stock is automatically restored.
-- ─────────────────────────────────────────────────────────────────────────────

-- Step 2: Create the table
CREATE TABLE IF NOT EXISTS public.manual_stock_sales (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  manual_stock_id     UUID NOT NULL REFERENCES public.manual_stock_entries(id) ON DELETE CASCADE,
  invoice_id          UUID NOT NULL REFERENCES public.invoices(id) ON DELETE CASCADE,
  size                TEXT NOT NULL,
  jodi_count          NUMERIC NOT NULL CHECK (jodi_count > 0),
  created_by          UUID REFERENCES public.profiles(id),
  created_at          TIMESTAMPTZ DEFAULT NOW()
);

-- Step 3: Indexes
CREATE INDEX IF NOT EXISTS idx_manual_stock_sales_stock   ON public.manual_stock_sales(manual_stock_id);
CREATE INDEX IF NOT EXISTS idx_manual_stock_sales_invoice ON public.manual_stock_sales(invoice_id);

-- Step 4: Row Level Security
ALTER TABLE public.manual_stock_sales ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "manual_stock_sales_select" ON public.manual_stock_sales;
CREATE POLICY "manual_stock_sales_select" ON public.manual_stock_sales
  FOR SELECT TO authenticated USING (TRUE);

DROP POLICY IF EXISTS "manual_stock_sales_insert" ON public.manual_stock_sales;
CREATE POLICY "manual_stock_sales_insert" ON public.manual_stock_sales
  FOR INSERT TO authenticated WITH CHECK (TRUE);

DROP POLICY IF EXISTS "manual_stock_sales_delete" ON public.manual_stock_sales;
CREATE POLICY "manual_stock_sales_delete" ON public.manual_stock_sales
  FOR DELETE TO authenticated USING (TRUE);

-- Step 5: RPC to record a sale (called when an invoice is created)
CREATE OR REPLACE FUNCTION public.record_manual_stock_sale(
  p_manual_stock_id  UUID,
  p_invoice_id       UUID,
  p_size             TEXT,
  p_jodi_count       NUMERIC,
  p_user_id          UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.';
  END IF;

  INSERT INTO manual_stock_sales (manual_stock_id, invoice_id, size, jodi_count, created_by)
  VALUES (p_manual_stock_id, p_invoice_id, p_size, p_jodi_count, p_user_id);
END;
$$;

GRANT EXECUTE ON FUNCTION public.record_manual_stock_sale(UUID, UUID, TEXT, NUMERIC, UUID)
  TO authenticated;
