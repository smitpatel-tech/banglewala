-- ============================================================
-- STAGE SKIPPING MIGRATION
-- Run this in the Supabase SQL Editor
-- Adds `target_stage` to stage_transactions and updates RPCs
-- to persist where the batch should go next.
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- STEP 1: Add target_stage column to stage_transactions
-- ────────────────────────────────────────────────────────────

ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS target_stage TEXT;

-- Optional check constraint to prevent invalid values
ALTER TABLE stage_transactions
  DROP CONSTRAINT IF EXISTS chk_target_stage;

ALTER TABLE stage_transactions
  ADD CONSTRAINT chk_target_stage CHECK (
    target_stage IS NULL OR target_stage IN (
      'raw_bangles', 'polish', 'gold', 'mena', 'packaging', 'inventory'
    )
  );

-- ────────────────────────────────────────────────────────────
-- STEP 2: Recreate batch_tracking_view to expose target_stage.
-- Must DROP first — PostgreSQL won't let CREATE OR REPLACE
-- add new columns or reorder existing ones.
-- ────────────────────────────────────────────────────────────

DROP VIEW IF EXISTS batch_tracking_view;

CREATE VIEW batch_tracking_view AS
SELECT
    r.id                   AS master_batch_id,
    r.design_id,
    d.name_en              AS design_name,
    d.photo_url            AS design_image,

    -- Raw stage
    r.worker_id            AS raw_worker_id,
    w_r.name               AS raw_worker_name,
    r.status               AS raw_status,
    r.weight_given         AS raw_weight_given,
    r.weight_received      AS raw_weight_received,
    r.transaction_date     AS raw_given_date,
    r.receive_date         AS raw_receive_date,

    -- Polish stage
    p.id                   AS polish_batch_id,
    p.worker_id            AS polish_worker_id,
    w_p.name               AS polish_worker_name,
    p.status               AS polish_status,
    p.weight_given         AS polish_weight_given,
    p.weight_received      AS polish_weight_received,
    p.transaction_date     AS polish_given_date,
    p.receive_date         AS polish_receive_date,
    p.target_stage         AS polish_target_stage,

    -- Gold stage
    g.id                   AS gold_batch_id,
    g.worker_id            AS gold_worker_id,
    w_g.name               AS gold_worker_name,
    g.status               AS gold_status,
    g.weight_given         AS gold_weight_given,
    g.weight_received      AS gold_weight_received,
    g.transaction_date     AS gold_given_date,
    g.receive_date         AS gold_receive_date,
    g.target_stage         AS gold_target_stage,

    -- Mena stage
    m.id                   AS mena_batch_id,
    m.worker_id            AS mena_worker_id,
    w_m.name               AS mena_worker_name,
    m.status               AS mena_status,
    m.weight_given         AS mena_weight_given,
    m.weight_received      AS mena_weight_received,
    m.transaction_date     AS mena_given_date,
    m.receive_date         AS mena_receive_date,
    m.target_stage         AS mena_target_stage

FROM stage_transactions r
LEFT JOIN designs  d    ON r.design_id   = d.id
LEFT JOIN workers  w_r  ON r.worker_id   = w_r.id
LEFT JOIN stage_transactions p ON p.source_batch_id = r.id
    AND p.stage = 'polish'
    AND p.transaction_type = 'give'
LEFT JOIN workers  w_p  ON p.worker_id   = w_p.id
LEFT JOIN stage_transactions g ON g.source_batch_id = p.id
    AND g.stage = 'gold'
    AND g.transaction_type = 'give'
LEFT JOIN workers  w_g  ON g.worker_id   = w_g.id
LEFT JOIN stage_transactions m ON m.source_batch_id = g.id
    AND m.stage = 'mena'
    AND m.transaction_type = 'give'
LEFT JOIN workers  w_m  ON m.worker_id   = w_m.id
WHERE r.stage = 'raw_bangles'
  AND r.transaction_type = 'give';


-- ────────────────────────────────────────────────────────────
-- STEP 3: Update receive_polish_work RPC
-- Adds p_target_stage parameter and persists it on the row.
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION receive_polish_work(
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
  v_give_row stage_transactions%ROWTYPE;
BEGIN
  -- 1. Lock and fetch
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
-- STEP 4: Update receive_gold_work RPC
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION receive_gold_work(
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

  -- 3. Return rejection metal to raw karigar if applicable
  IF p_rejection_weight_g > 0 AND v_give_row.source_batch_id IS NOT NULL THEN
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
-- STEP 5: Update receive_mena_work RPC
-- ────────────────────────────────────────────────────────────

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
    'hisab_month',       p_hisab_month,
    'target_stage',      p_target_stage
  );

EXCEPTION
  WHEN OTHERS THEN
    RAISE;
END;
$$;
