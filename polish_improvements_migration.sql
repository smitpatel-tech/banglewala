-- Polish Improvements Migration
-- 1. Change sets_given to numeric (allow decimals like 12.5)
-- 2. Change size_jodi_given values to allow decimals (JSONB already supports this)
-- 3. Add rejection_given_to column

-- Note: size_jodi_given is JSONB so it already supports decimals natively.
-- We only need to change the sets_given column type.

ALTER TABLE stage_transactions
  ALTER COLUMN sets_given TYPE numeric USING sets_given::numeric;

-- Add the rejection_given_to column
ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS rejection_given_to text;
