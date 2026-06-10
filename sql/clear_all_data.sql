-- ============================================================
-- CLEAR ALL TRANSACTIONAL DATA (KEEP MASTER DATA)
-- Run this in the Supabase SQL Editor
--
-- This script will wipe:
-- 1. All manufacturing stages (giving, receiving, hisab)
-- 2. Metal account balances (purchases, given, scrap)
-- 3. Packaging batches
-- 4. Manual and factory stock
-- 5. Invoices and payments
--
-- It will KEEP:
-- 1. Designs
-- 2. Workers
-- 3. Customers
-- 4. Packaging Types
-- 5. Business Settings
-- ============================================================

TRUNCATE TABLE 
  stage_transactions,
  metal_purchases,
  karigar_metal_given,
  scrap_log,
  manual_stock_entries,
  invoices,
  invoice_items,
  payments
CASCADE;
