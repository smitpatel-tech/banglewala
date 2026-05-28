-- ============================================================
-- MENA SECTION MIGRATION
-- Run this in Supabase SQL Editor
-- ============================================================

-- ============================================================
-- RPC: receive_mena_work
-- ============================================================

CREATE OR REPLACE FUNCTION receive_mena_work(
  p_give_tx_id             UUID,
  p_received_weight_g      NUMERIC,
  p_sets_received          NUMERIC,
  p_carry_received         INT,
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
    AND stage = 'mena'
    AND transaction_type = 'give'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Mena assignment not found or already completed: %', p_give_tx_id;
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
        'Auto-credit: mena rejection from batch #' || SUBSTRING(v_give_row.source_batch_id::TEXT, 1, 8),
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

-- ============================================================
-- RPC: cancel_mena_assignment
-- ============================================================

CREATE OR REPLACE FUNCTION cancel_mena_assignment(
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
    RAISE EXCEPTION 'Only the owner can cancel mena assignments';
  END IF;

  UPDATE stage_transactions
  SET status = 'cancelled', updated_at = NOW()
  WHERE id = p_give_tx_id
    AND stage = 'mena'
    AND transaction_type = 'give'
    AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Assignment not found or cannot be cancelled';
  END IF;

  RETURN TRUE;
END;
$$;

-- ============================================================
-- RPC: settle_mena_month
-- ============================================================

CREATE OR REPLACE FUNCTION settle_mena_month(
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
    AND stage = 'mena'
    AND transaction_type = 'give'
    AND status = 'completed'
    AND hisab_month = p_hisab_month;

  -- Mark all receipts as settled
  UPDATE stage_transactions
  SET is_settled = TRUE, updated_at = NOW()
  WHERE worker_id = p_worker_id
    AND stage = 'mena'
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
    p_worker_id, 'mena', p_hisab_month,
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
