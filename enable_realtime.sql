-- ============================================================
-- Enable Supabase Realtime for batch tracking
--
-- Run this ONCE in your Supabase SQL Editor.
-- This allows the Flutter app to receive live change notifications
-- from stage_transactions and batch_packaging_entries so all screens
-- auto-refresh when batches move between stages.
-- ============================================================

-- 1. Enable REPLICA IDENTITY FULL so Supabase Realtime can broadcast
--    the full row data (not just the changed columns) for UPDATE events.
ALTER TABLE public.stage_transactions
  REPLICA IDENTITY FULL;

ALTER TABLE public.batch_packaging_entries
  REPLICA IDENTITY FULL;

-- 2. Add both tables to the Supabase Realtime publication.
--    (supabase_realtime is the default publication name)
ALTER PUBLICATION supabase_realtime
  ADD TABLE public.stage_transactions;

ALTER PUBLICATION supabase_realtime
  ADD TABLE public.batch_packaging_entries;
