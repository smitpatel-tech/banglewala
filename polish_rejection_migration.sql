-- ============================================================
-- POLISH REJECTION SYSTEM MIGRATION
-- Run this in Supabase SQL Editor
-- ============================================================

-- 1. Add per-size rejection JSONB columns to stage_transactions
--    size_rejection_jodi: {"2/2": 3, "2/4": 2} -- full pairs rejected per size
--    size_rejection_bangles: {"2/2": 1, "2/4": 0} -- single (surplus) bangles rejected per size

ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS size_rejection_jodi    JSONB DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS size_rejection_bangles JSONB DEFAULT '{}'::jsonb;

-- ============================================================
-- RPC: receive_polish_work  (updated)
-- Replaces the previous version. Now accepts size-based rejection maps.
-- ============================================================

CREATE OR REPLACE FUNCTION receive_polish_work(
  p_give_tx_id             UUID,
  p_received_weight_g      NUMERIC,
  p_sets_received          NUMERIC,      -- now NUMERIC to support decimals
  p_carry_received         INT,          -- kept for backwards compat, pass 0
  p_rejection_bangles      INT,
  p_rejection_weight_g     NUMERIC,
  p_rate                   NUMERIC,
  p_amount_payable         NUMERIC,
  p_receive_date           TIMESTAMPTZ,
  p_hisab_month            TEXT,
  p_notes                  TEXT,
  p_user_id                UUID,
  p_size_rejection_jodi    JSONB DEFAULT '{}'::jsonb,
  p_size_rejection_bangles JSONB DEFAULT '{}'::jsonb
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_give_row         stage_transactions%ROWTYPE;
  v_source_batch_row stage_transactions%ROWTYPE;
  v_raw_karigar_id   UUID;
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

  -- 2. Mark the give row as completed with size-based rejection data
  UPDATE stage_transactions
  SET
    status                  = 'completed',
    weight_received         = p_received_weight_g,
    sets_received           = p_sets_received,
    carry_bangles_received  = p_carry_received,
    rejection_bangles_count = p_rejection_bangles,
    rejection_weight_grams  = p_rejection_weight_g,
    size_rejection_jodi     = p_size_rejection_jodi,
    size_rejection_bangles  = p_size_rejection_bangles,
    rate                    = p_rate,
    amount_payable          = p_amount_payable,
    receive_date            = p_receive_date,
    hisab_month             = p_hisab_month,
    notes                   = COALESCE(p_notes, notes),
    is_paid                 = FALSE,
    updated_at              = NOW()
  WHERE id = p_give_tx_id;

  -- 3. Return rejection weight to raw karigar balance if applicable
  IF p_rejection_weight_g > 0 AND v_give_row.source_batch_id IS NOT NULL THEN
    SELECT * INTO v_source_batch_row
    FROM stage_transactions
    WHERE id = v_give_row.source_batch_id;

    IF FOUND THEN
      v_raw_karigar_id := v_source_batch_row.worker_id;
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
    'success',           TRUE,
    'give_tx_id',        p_give_tx_id,
    'amount_payable',    p_amount_payable,
    'sets_received',     p_sets_received,
    'rejection_bangles', p_rejection_bangles,
    'rejection_weight',  p_rejection_weight_g,
    'hisab_month',       p_hisab_month
  );

EXCEPTION
  WHEN OTHERS THEN
    RAISE;
END;
$$;
