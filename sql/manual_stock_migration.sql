-- ============================================================
-- MIGRATION: manual_stock_entries
-- Run this in the Supabase SQL Editor ONCE.
-- Creates a table for manually added stock items.
-- ============================================================

CREATE TABLE IF NOT EXISTS manual_stock_entries (
    id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    design_id           UUID NOT NULL REFERENCES designs(id) ON DELETE RESTRICT,
    sizes_jodi          JSONB NOT NULL DEFAULT '{}',
    avg_price_per_jodi  NUMERIC(10, 2),
    section             TEXT CHECK (section IN ('A', 'B', 'C', 'D')),
    notes               TEXT,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_by          UUID REFERENCES auth.users(id)
);

-- Index for fast lookups by design
CREATE INDEX IF NOT EXISTS idx_manual_stock_design_id
    ON manual_stock_entries(design_id);

-- Enable Row Level Security
ALTER TABLE manual_stock_entries ENABLE ROW LEVEL SECURITY;

-- Policy: allow all operations for authenticated users (adjust to your org's policy)
CREATE POLICY "Authenticated users can manage manual stock"
    ON manual_stock_entries
    FOR ALL
    TO authenticated
    USING (true)
    WITH CHECK (true);
