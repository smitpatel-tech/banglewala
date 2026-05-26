-- ============================================================
-- POLISH SECTION MIGRATION
-- Run this in Supabase SQL Editor
-- ============================================================

-- 1. Add avg_weight_per_set JSONB to designs
--    Stores average weight per set (in GRAMS) for each size.
--    e.g. {"2/2": 18.5, "2/4": 22.0, "2/6": 25.5, "2/8": 30.0, "2/10": 36.0}
ALTER TABLE designs
  ADD COLUMN IF NOT EXISTS avg_weight_per_set JSONB DEFAULT '{}';

-- 2. Add karigar_id auto-sequence to workers (if missing)
ALTER TABLE workers
  ADD COLUMN IF NOT EXISTS karigar_id SERIAL;

-- 3. Add status text field to workers (replaces is_active for richer state)
ALTER TABLE workers
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active'
    CHECK (status IN ('active', 'vacation', 'fired'));

-- Backfill status from is_active
UPDATE workers SET status = CASE WHEN is_active THEN 'active' ELSE 'fired' END
  WHERE status IS NULL;

-- 4. Add Polish-specific columns to stage_transactions
--    These are only populated for stage = 'polish' rows.

ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS design_id UUID REFERENCES designs(id),
  ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'active'
    CHECK (status IN ('active', 'completed', 'cancelled')),
  ADD COLUMN IF NOT EXISTS receive_date TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS source_batch_id UUID REFERENCES stage_transactions(id),
  ADD COLUMN IF NOT EXISTS carry_bangles_given INT DEFAULT 0,
  ADD COLUMN IF NOT EXISTS carry_bangles_received INT DEFAULT 0,
  ADD COLUMN IF NOT EXISTS rejection_bangles_count INT DEFAULT 0,
  ADD COLUMN IF NOT EXISTS rejection_weight_grams NUMERIC(10,3) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sets_given INT DEFAULT 0,
  ADD COLUMN IF NOT EXISTS sets_received INT DEFAULT 0,
  ADD COLUMN IF NOT EXISTS size_weights_given JSONB DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS size_weights_received JSONB DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS hisab_month TEXT,
  ADD COLUMN IF NOT EXISTS is_settled BOOLEAN DEFAULT FALSE;

-- Backfill status from existing rows
UPDATE stage_transactions SET status = 'active'   WHERE status IS NULL AND weight_received IS NULL;
UPDATE stage_transactions SET status = 'completed' WHERE status IS NULL AND weight_received IS NOT NULL;

-- 5. Indexes for common queries
CREATE INDEX IF NOT EXISTS idx_st_stage         ON stage_transactions(stage);
CREATE INDEX IF NOT EXISTS idx_st_worker_stage  ON stage_transactions(worker_id, stage);
CREATE INDEX IF NOT EXISTS idx_st_source_batch  ON stage_transactions(source_batch_id);
CREATE INDEX IF NOT EXISTS idx_st_status        ON stage_transactions(status);
CREATE INDEX IF NOT EXISTS idx_st_hisab_month   ON stage_transactions(hisab_month);

-- 6. Monthly settlements: ensure stage constraint includes polish
--    (it already does from schema.sql)

-- ============================================================
-- RPC: receive_polish_work
-- Atomically:
--   1. Inserts into stage_transactions (receipt row with transaction_type='receive')
--   2. Updates the give-row status to 'completed'
--   3. Adds rejection weight back to the source raw-batch karigar's metal balance
--      by inserting a negative karigar_metal_given row (credit back)
-- ============================================================

CREATE OR REPLACE FUNCTION receive_polish_work(
  p_give_tx_id           UUID,        -- the polish assignment (give) tx ID
  p_received_weight_g    NUMERIC,     -- weight received in grams
  p_sets_received        INT,         -- payable complete sets
  p_carry_received       INT,         -- carry bangles (not payable)
  p_rejection_bangles    INT,         -- rejected bangle count
  p_rejection_weight_g   NUMERIC,     -- rejection weight in grams (calculated)
  p_rate                 NUMERIC,     -- rate per set
  p_amount_payable       NUMERIC,     -- sets_received * rate
  p_receive_date         TIMESTAMPTZ,
  p_hisab_month          TEXT,        -- 'YYYY-MM'
  p_notes                TEXT,
  p_user_id              UUID         -- profiles.id of performer
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_give_row             stage_transactions%ROWTYPE;
  v_source_batch_row     stage_transactions%ROWTYPE;
  v_raw_karigar_id       UUID;
  v_receipt_id           UUID;
BEGIN
  -- 1. Lock and fetch the give row
  SELECT * INTO v_give_row
  FROM stage_transactions
  WHERE id = p_give_tx_id
    AND stage = 'polish'
    AND transaction_type = 'give'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Polish assignment not found or already completed: %', p_give_tx_id;
  END IF;

  -- 2. Mark the give row as completed
  UPDATE stage_transactions
  SET
    status                  = 'completed',
    weight_received         = p_received_weight_g,
    sets_received           = p_sets_received,
    carry_bangles_received  = p_carry_received,
    rejection_bangles_count = p_rejection_bangles,
    rejection_weight_grams  = p_rejection_weight_g,
    rate                    = p_rate,
    amount_payable          = p_amount_payable,
    receive_date            = p_receive_date,
    hisab_month             = p_hisab_month,
    notes                   = COALESCE(p_notes, notes),
    is_paid                 = FALSE,
    updated_at              = NOW()
  WHERE id = p_give_tx_id;

  -- 3. Return rejection weight to the raw-bangles karigar's metal balance.
  --    The source_batch_id on the give row points to the raw_bangles batch.
  --    That raw_bangles batch's worker_id is the raw karigar.
  IF p_rejection_weight_g > 0 AND v_give_row.source_batch_id IS NOT NULL THEN
    SELECT * INTO v_source_batch_row
    FROM stage_transactions
    WHERE id = v_give_row.source_batch_id;

    IF FOUND THEN
      v_raw_karigar_id := v_source_batch_row.worker_id;
      -- Insert a credit row in karigar_metal_given (positive = metal returned to karigar balance)
      INSERT INTO karigar_metal_given (worker_id, date, weight_kg, notes, created_by)
      VALUES (
        v_raw_karigar_id,
        p_receive_date::DATE,
        p_rejection_weight_g / 1000.0,
        'Auto-credit: polish rejection from batch #' || SUBSTRING(v_give_row.source_batch_id::TEXT, 1, 8),
        p_user_id
      );
    END IF;
  END IF;

  -- 4. Return success payload
  RETURN jsonb_build_object(
    'success',          TRUE,
    'give_tx_id',       p_give_tx_id,
    'amount_payable',   p_amount_payable,
    'sets_received',    p_sets_received,
    'carry_received',   p_carry_received,
    'rejection_bangles',p_rejection_bangles,
    'rejection_weight', p_rejection_weight_g,
    'hisab_month',      p_hisab_month
  );

EXCEPTION
  WHEN OTHERS THEN
    RAISE;
END;
$$;

-- ============================================================
-- RPC: cancel_polish_assignment
-- Atomically cancels a polish give-assignment and
-- returns weight back to source batch's unassigned pool
-- (tracked via the give-row status change).
-- ============================================================

CREATE OR REPLACE FUNCTION cancel_polish_assignment(
  p_give_tx_id UUID,
  p_user_id    UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_role TEXT;
BEGIN
  -- Only owner can cancel
  SELECT role INTO v_role FROM profiles WHERE id = p_user_id;
  IF v_role != 'owner' THEN
    RAISE EXCEPTION 'Only the owner can cancel polish assignments';
  END IF;

  UPDATE stage_transactions
  SET status = 'cancelled', updated_at = NOW()
  WHERE id = p_give_tx_id
    AND stage = 'polish'
    AND transaction_type = 'give'
    AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assignment not found or cannot be cancelled';
  END IF;

  RETURN TRUE;
END;
$$;

-- ============================================================
-- RPC: settle_polish_month
-- Marks all completed, unsettled polish receipts for a
-- karigar+month as settled, and inserts a payment entry
-- into monthly_settlements.
-- ============================================================

CREATE OR REPLACE FUNCTION settle_polish_month(
  p_worker_id    UUID,
  p_hisab_month  TEXT,   -- 'YYYY-MM'
  p_amount_paid  NUMERIC,
  p_payment_mode TEXT,
  p_reference    TEXT,
  p_user_id      UUID
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_role         TEXT;
  v_total_earned NUMERIC;
BEGIN
  SELECT role INTO v_role FROM profiles WHERE id = p_user_id;
  IF v_role != 'owner' THEN
    RAISE EXCEPTION 'Only the owner can settle monthly hisab';
  END IF;

  -- Calculate total earned this month
  SELECT COALESCE(SUM(amount_payable), 0) INTO v_total_earned
  FROM stage_transactions
  WHERE worker_id = p_worker_id
    AND stage = 'polish'
    AND transaction_type = 'give'
    AND status = 'completed'
    AND hisab_month = p_hisab_month;

  -- Mark all receipts as settled
  UPDATE stage_transactions
  SET is_settled = TRUE, updated_at = NOW()
  WHERE worker_id = p_worker_id
    AND stage = 'polish'
    AND transaction_type = 'give'
    AND status = 'completed'
    AND hisab_month = p_hisab_month
    AND is_settled = FALSE;

  -- Upsert monthly_settlements row
  INSERT INTO monthly_settlements (
    worker_id, stage, month_year,
    total_earned, balance_paid,
    payment_date, payment_mode, payment_reference,
    is_settled, settled_by
  ) VALUES (
    p_worker_id, 'polish', p_hisab_month,
    v_total_earned, p_amount_paid,
    NOW()::DATE, p_payment_mode, p_reference,
    TRUE, p_user_id
  )
  ON CONFLICT (worker_id, month_year)
  DO UPDATE SET
    total_earned      = EXCLUDED.total_earned,
    balance_paid      = EXCLUDED.balance_paid,
    payment_date      = EXCLUDED.payment_date,
    payment_mode      = EXCLUDED.payment_mode,
    payment_reference = EXCLUDED.payment_reference,
    is_settled        = TRUE,
    settled_by        = EXCLUDED.settled_by,
    updated_at        = NOW();

  RETURN TRUE;
END;
$$;
