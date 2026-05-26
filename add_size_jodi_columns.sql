-- Add per-size Jodi columns to stage_transactions table
-- Run this in your Supabase SQL Editor

ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS size_jodi_given JSONB DEFAULT '{}'::jsonb;

ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS size_jodi_received JSONB DEFAULT '{}'::jsonb;
