-- ============================================================
-- INVOICE SALES TRACKING FOR FACTORY BATCHES
-- Run this in the Supabase SQL Editor.
--
-- Creates the batch_sales table to track how many jodis from
-- each factory batch have been sold on invoices. This enables
-- the Stock tab to show correct available quantities.
-- ============================================================

-- 1. Create batch_sales table
CREATE TABLE IF NOT EXISTS batch_sales (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  master_batch_id   UUID NOT NULL REFERENCES stage_transactions(id) ON DELETE CASCADE,
  invoice_id        UUID NOT NULL,   -- reference to the invoice (soft FK)
  size              TEXT NOT NULL,
  jodi_count        NUMERIC NOT NULL DEFAULT 0,
  notes             TEXT,
  created_by        UUID,
  created_at        TIMESTAMPTZ DEFAULT NOW()
);

-- Index for fast lookups by batch
CREATE INDEX IF NOT EXISTS idx_batch_sales_batch ON batch_sales(master_batch_id);

-- Enable RLS
ALTER TABLE batch_sales ENABLE ROW LEVEL SECURITY;

-- Policy: authenticated users can read
DROP POLICY IF EXISTS "batch_sales_select" ON batch_sales;
CREATE POLICY "batch_sales_select" ON batch_sales
  FOR SELECT TO authenticated USING (TRUE);

-- Policy: authenticated users can insert
DROP POLICY IF EXISTS "batch_sales_insert" ON batch_sales;
CREATE POLICY "batch_sales_insert" ON batch_sales
  FOR INSERT TO authenticated WITH CHECK (TRUE);

-- 2. RPC to deduct factory batch stock when an invoice is created
CREATE OR REPLACE FUNCTION public.deduct_batch_stock(
  p_master_batch_id  UUID,
  p_invoice_id       UUID,
  p_size             TEXT,
  p_jodi_count       NUMERIC,
  p_user_id          UUID
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO batch_sales (master_batch_id, invoice_id, size, jodi_count, created_by)
  VALUES (p_master_batch_id, p_invoice_id, p_size, p_jodi_count, p_user_id);
END;
$$;
