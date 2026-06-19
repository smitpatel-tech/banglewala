-- ============================================================
-- FIX SCRAP LOGS FOR GOLD AND MENA
-- Run this in the Supabase SQL Editor
-- This updates receive_gold_work and receive_mena_work
-- to properly insert rejection weight into the scrap_log table,
-- ensuring the 'date' and 'design_id' columns are provided.
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- 1: Update receive_gold_work
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.receive_gold_work(
  p_give_tx_id             UUID,
  p_received_weight_g      NUMERIC,
  p_rejection_bangles      INT,
  p_rejection_weight_g     NUMERIC,
  p_rate                   NUMERIC,
  p_amount_payable         NUMERIC,
  p_receive_date           TIMESTAMPTZ,
  p_hisab_month            TEXT,
  p_notes                  TEXT,
  p_user_id                UUID,
  p_size_rejection_jodi    JSONB    DEFAULT '{}'::jsonb,
  p_size_rejection_bangles JSONB    DEFAULT '{}'::jsonb,
  p_target_stage           TEXT     DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_give_row         stage_transactions%ROWTYPE;
  v_source_batch_row stage_transactions%ROWTYPE;
  v_raw_karigar_id   UUID;
  v_rejection_jodi   INT;
BEGIN
  -- 1. Lock and fetch
  SELECT * INTO v_give_row
  FROM stage_transactions
  WHERE id = p_give_tx_id
    AND stage = 'gold'
    AND transaction_type = 'give'
    AND status = 'active'
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Gold assignment not found or already completed: %', p_give_tx_id;
  END IF;

  -- 2. Mark completed with target_stage
  UPDATE stage_transactions
  SET
    status                  = 'completed',
    weight_received         = p_received_weight_g,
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
    target_stage            = p_target_stage,
    updated_at              = NOW()
  WHERE id = p_give_tx_id;

  -- 3. Return rejection metal to raw karigar AND log in scrap_log
  IF p_rejection_weight_g > 0 AND v_give_row.source_batch_id IS NOT NULL THEN
    
    -- Calculate rejection jodis from json map
    SELECT COALESCE(SUM(value::NUMERIC)::INT, 0)
      INTO v_rejection_jodi
      FROM jsonb_each_text(p_size_rejection_jodi);
      
    -- Insert into scrap_log so it shows in Scrap Section
    INSERT INTO scrap_log (
      date, source_stage, design_id, weight_kg,
      jodi_count, notes, created_by, created_at
    ) VALUES (
      p_receive_date::DATE, 'gold', v_give_row.design_id, p_rejection_weight_g / 1000.0,
      v_rejection_jodi, 'Auto: gold rejection from assignment #' || SUBSTRING(p_give_tx_id::TEXT, 1, 8), p_user_id, NOW()
    );

    SELECT * INTO v_source_batch_row
    FROM stage_transactions
    WHERE id = v_give_row.source_batch_id;

    IF FOUND THEN
      -- Walk up to raw karigar via polish source
      SELECT worker_id INTO v_raw_karigar_id
      FROM stage_transactions
      WHERE id = v_source_batch_row.source_batch_id
        AND stage = 'raw_bangles';

      IF v_raw_karigar_id IS NOT NULL THEN
        INSERT INTO karigar_metal_given (worker_id, date, weight_kg, notes, created_by)
        VALUES (
          v_raw_karigar_id,
          p_receive_date::DATE,
          p_rejection_weight_g / 1000.0,
          'Auto-credit: gold rejection from batch #' || SUBSTRING(v_give_row.source_batch_id::TEXT, 1, 8),
          p_user_id
        );
      END IF;
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'success',           TRUE,
    'give_tx_id',        p_give_tx_id,
    'amount_payable',    p_amount_payable,
    'rejection_bangles', p_rejection_bangles,
    'rejection_weight',  p_rejection_weight_g,
    'hisab_month',       p_hisab_month,
    'target_stage',      p_target_stage
  );

EXCEPTION
  WHEN OTHERS THEN RAISE;
END;
$$;


-- ────────────────────────────────────────────────────────────
-- 2: Update receive_mena_work
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION public.receive_mena_work(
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
  p_size_rejection_jodi    JSONB    DEFAULT '{}'::jsonb,
  p_size_rejection_bangles JSONB    DEFAULT '{}'::jsonb,
  p_target_stage           TEXT     DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_give_row         stage_transactions%ROWTYPE;
  v_source_batch_row stage_transactions%ROWTYPE;
  v_raw_karigar_id   UUID;
  v_rejection_jodi   INT;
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

  -- 2. Mark the give row as completed with target_stage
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
    target_stage            = p_target_stage,
    updated_at              = NOW()
  WHERE id = p_give_tx_id;

  -- 3. Return rejection metal to raw karigar AND log in scrap_log
  IF p_rejection_weight_g > 0 AND v_give_row.source_batch_id IS NOT NULL THEN
    
    -- Calculate rejection jodis from json map
    SELECT COALESCE(SUM(value::NUMERIC)::INT, 0)
      INTO v_rejection_jodi
      FROM jsonb_each_text(p_size_rejection_jodi);
      
    -- Insert into scrap_log so it shows in Scrap Section
    INSERT INTO scrap_log (
      date, source_stage, design_id, weight_kg,
      jodi_count, notes, created_by, created_at
    ) VALUES (
      p_receive_date::DATE, 'mena', v_give_row.design_id, p_rejection_weight_g / 1000.0,
      v_rejection_jodi, 'Auto: mena rejection from assignment #' || SUBSTRING(p_give_tx_id::TEXT, 1, 8), p_user_id, NOW()
    );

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

  RETURN jsonb_build_object(
    'success',           TRUE,
    'give_tx_id',        p_give_tx_id,
    'amount_payable',    p_amount_payable,
    'sets_received',     p_sets_received,
    'rejection_bangles', p_rejection_bangles,
    'rejection_weight',  p_rejection_weight_g,
    'hisab_month',       p_hisab_month,
    'target_stage',      p_target_stage
  );

EXCEPTION
  WHEN OTHERS THEN
    RAISE;
END;
$$;
