-- Migration: Add size_jodi_given to stage_transactions
-- Description: Tracks the number of Jodi given per size in the Polish give work flow.

ALTER TABLE stage_transactions 
ADD COLUMN IF NOT EXISTS size_jodi_given JSONB;
