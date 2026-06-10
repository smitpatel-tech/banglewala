-- ============================================================
-- MANUFACTURING COST PER JODI MIGRATION
-- Run this once in the Supabase SQL Editor
-- ============================================================

-- ── Step 1: Add columns to stage_transactions ─────────────────────────────────

-- Stores the purchase rate of the raw metal (₹ per gram) for the raw_bangles row
ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS metal_rate_per_gram NUMERIC(10, 4);

-- Stores the final calculated cost per jodi on the MASTER batch row (raw_bangles give)
ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS cost_per_jodi NUMERIC(10, 2);

-- ── Step 2: Recreate batch_tracking_view to expose new columns ────────────────
-- Must DROP first (Postgres won't let CREATE OR REPLACE change the column list)

DROP VIEW IF EXISTS batch_tracking_view;

CREATE VIEW batch_tracking_view AS
SELECT
    r.id                        AS master_batch_id,
    r.design_id,
    d.name_en                   AS design_name,
    d.photo_url                 AS design_image,
    d.design_number,

    -- Raw stage
    r.worker_id                 AS raw_worker_id,
    w_r.name                    AS raw_worker_name,
    r.status                    AS raw_status,
    r.weight_given              AS raw_weight_given,
    r.weight_received           AS raw_weight_received,
    r.rejection_weight_grams    AS raw_rejection_weight,
    r.transaction_date          AS raw_given_date,
    r.receive_date              AS raw_receive_date,
    r.target_stage              AS raw_target_stage,
    r.metal_rate_per_gram       AS raw_metal_rate_per_gram,
    r.cost_per_jodi             AS cost_per_jodi,

    -- Polish stage
    p.id                        AS polish_batch_id,
    p.worker_id                 AS polish_worker_id,
    w_p.name                    AS polish_worker_name,
    p.status                    AS polish_status,
    p.weight_given              AS polish_weight_given,
    p.weight_received           AS polish_weight_received,
    p.rejection_weight_grams    AS polish_rejection_weight,
    p.transaction_date          AS polish_given_date,
    p.receive_date              AS polish_receive_date,
    p.target_stage              AS polish_target_stage,

    -- Gold stage
    g.id                        AS gold_batch_id,
    g.worker_id                 AS gold_worker_id,
    w_g.name                    AS gold_worker_name,
    g.status                    AS gold_status,
    g.weight_given              AS gold_weight_given,
    g.weight_received           AS gold_weight_received,
    g.rejection_weight_grams    AS gold_rejection_weight,
    g.transaction_date          AS gold_given_date,
    g.receive_date              AS gold_receive_date,
    g.target_stage              AS gold_target_stage,

    -- Mena stage
    m.id                        AS mena_batch_id,
    m.worker_id                 AS mena_worker_id,
    w_m.name                    AS mena_worker_name,
    m.status                    AS mena_status,
    m.weight_given              AS mena_weight_given,
    m.weight_received           AS mena_weight_received,
    m.rejection_weight_grams    AS mena_rejection_weight,
    m.transaction_date          AS mena_given_date,
    m.receive_date              AS mena_receive_date,
    m.target_stage              AS mena_target_stage,
    m.size_jodi_given           AS mena_size_jodi_given,
    m.size_jodi_received        AS mena_size_jodi_received,
    m.size_weights_given        AS mena_size_weights_given,
    m.size_weights_received     AS mena_size_weights_received,

    -- Packaging stage
    pk.id                       AS pack_batch_id,
    pk.worker_id                AS pack_worker_id,
    w_pk.name                   AS pack_worker_name,
    pk.status                   AS pack_status,
    pk.rejection_weight_grams   AS pack_rejection_weight_grams,
    pk.size_rejection_jodi      AS pack_size_rejection_jodi,
    pk.transaction_date         AS pack_given_date,
    pk.receive_date             AS pack_receive_date

FROM stage_transactions r
LEFT JOIN designs   d    ON r.design_id   = d.id
LEFT JOIN workers   w_r  ON r.worker_id   = w_r.id

LEFT JOIN stage_transactions p  ON p.source_batch_id = r.id
    AND p.stage            = 'polish'
    AND p.transaction_type = 'give'
LEFT JOIN workers   w_p  ON p.worker_id   = w_p.id

LEFT JOIN stage_transactions g  ON g.source_batch_id = p.id
    AND g.stage            = 'gold'
    AND g.transaction_type = 'give'
LEFT JOIN workers   w_g  ON g.worker_id   = w_g.id

LEFT JOIN stage_transactions m  ON m.source_batch_id = g.id
    AND m.stage            = 'mena'
    AND m.transaction_type = 'give'
LEFT JOIN workers   w_m  ON m.worker_id   = w_m.id

LEFT JOIN stage_transactions pk ON pk.source_batch_id = m.id
    AND pk.stage           = 'packaging'
    AND pk.transaction_type = 'give'
LEFT JOIN workers   w_pk ON pk.worker_id  = w_pk.id

WHERE r.stage            = 'raw_bangles'
  AND r.transaction_type = 'give';

-- ── Step 3: Create calculate_batch_cost RPC ───────────────────────────────────
-- Computes the total cost of manufacturing a batch and writes cost_per_jodi
-- back to the master batch (raw_bangles) row.
--
-- Cost = Metal Cost + Labor Cost
-- Metal Cost  = metal_rate_per_gram * weight_given (grams, raw stage)
-- Labor costs = rate * weight_received/1000 (kg) for weight-based stages
--             = rate * jodi_received for mena (jodi-based)
--             = rate * jodi_received for packaging (jodi-based, if rate exists)
-- Cost Per Jodi = Total Cost / total_jodis_received

CREATE OR REPLACE FUNCTION calculate_batch_cost(p_master_batch_id UUID)
RETURNS NUMERIC
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_raw         stage_transactions%ROWTYPE;
  v_metal_cost  NUMERIC := 0;
  v_labor_cost  NUMERIC := 0;
  v_total_cost  NUMERIC := 0;
  v_total_jodis NUMERIC := 0;
  v_cost_per_jodi NUMERIC := 0;

  -- Temp variables for stage loops
  v_stage_cost  NUMERIC;
  v_jodis       NUMERIC;
BEGIN
  -- 1. Fetch master (raw) row
  SELECT * INTO v_raw
  FROM stage_transactions
  WHERE id              = p_master_batch_id
    AND stage           = 'raw_bangles'
    AND transaction_type = 'give';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Master batch % not found', p_master_batch_id;
  END IF;

  -- 2. Metal cost: rate_per_gram * weight_given_grams
  IF v_raw.metal_rate_per_gram IS NOT NULL AND v_raw.weight_given IS NOT NULL THEN
    v_metal_cost := v_raw.metal_rate_per_gram * v_raw.weight_given;
  END IF;

  -- 3. Labor cost for weight-based stages (raw_bangles, polish, gold)
  --    rate is per kg → convert weight_received from grams to kg
  SELECT COALESCE(SUM(
      CASE
        WHEN weight_received IS NOT NULL AND rate IS NOT NULL
        THEN (weight_received / 1000.0) * rate
        ELSE 0
      END
    ), 0)
  INTO v_stage_cost
  FROM stage_transactions
  WHERE source_batch_id IN (
      -- raw row itself (no source_batch_id = master) + all descendants
      SELECT id FROM stage_transactions WHERE id = p_master_batch_id
      UNION ALL
      SELECT st.id FROM stage_transactions st
      WHERE st.source_batch_id = p_master_batch_id
        AND st.stage = 'polish'
      UNION ALL
      SELECT st2.id FROM stage_transactions st2
      JOIN stage_transactions st1 ON st1.id = st2.source_batch_id
        AND st1.stage = 'polish'
      WHERE st1.source_batch_id = p_master_batch_id
        AND st2.stage = 'gold'
    )
    AND stage IN ('raw_bangles', 'polish', 'gold')
    AND transaction_type = 'give'
    AND status = 'completed';

  -- Also include the raw row's own labor cost
  IF v_raw.weight_received IS NOT NULL AND v_raw.rate IS NOT NULL THEN
    v_stage_cost := v_stage_cost + (v_raw.weight_received / 1000.0) * v_raw.rate;
  END IF;

  v_labor_cost := v_stage_cost;

  -- 4. Labor cost for mena (rate per jodi)
  SELECT COALESCE(SUM(
      CASE
        WHEN amount_payable IS NOT NULL THEN amount_payable
        WHEN jodi_received IS NOT NULL AND rate IS NOT NULL
        THEN jodi_received * rate
        ELSE 0
      END
    ), 0),
    COALESCE(SUM(
      COALESCE(jodi_received::NUMERIC, 0)
    ), 0)
  INTO v_stage_cost, v_total_jodis
  FROM stage_transactions mena_tx
  JOIN stage_transactions gold_tx ON gold_tx.id = mena_tx.source_batch_id
    AND gold_tx.stage = 'gold'
  JOIN stage_transactions polish_tx ON polish_tx.id = gold_tx.source_batch_id
    AND polish_tx.stage = 'polish'
  WHERE polish_tx.source_batch_id = p_master_batch_id
    AND mena_tx.stage = 'mena'
    AND mena_tx.transaction_type = 'give'
    AND mena_tx.status = 'completed';

  v_labor_cost := v_labor_cost + v_stage_cost;

  -- Also get total jodis from mena_size_jodi_received if jodi_received is null
  IF v_total_jodis = 0 THEN
    SELECT COALESCE(SUM(
        (SELECT SUM(value::NUMERIC)
         FROM jsonb_each_text(COALESCE(size_jodi_received, '{}'::jsonb)))
      ), 0)
    INTO v_total_jodis
    FROM stage_transactions mena_tx
    JOIN stage_transactions gold_tx ON gold_tx.id = mena_tx.source_batch_id
      AND gold_tx.stage = 'gold'
    JOIN stage_transactions polish_tx ON polish_tx.id = gold_tx.source_batch_id
      AND polish_tx.stage = 'polish'
    WHERE polish_tx.source_batch_id = p_master_batch_id
      AND mena_tx.stage = 'mena'
      AND mena_tx.transaction_type = 'give'
      AND mena_tx.status = 'completed';
  END IF;

  -- 5. Labor cost for packaging (rate per jodi if set)
  SELECT COALESCE(SUM(
      CASE
        WHEN amount_payable IS NOT NULL THEN amount_payable
        WHEN jodi_received IS NOT NULL AND rate IS NOT NULL
        THEN jodi_received * rate
        ELSE 0
      END
    ), 0)
  INTO v_stage_cost
  FROM stage_transactions pack_tx
  JOIN stage_transactions mena_tx ON mena_tx.id = pack_tx.source_batch_id
    AND mena_tx.stage = 'mena'
  JOIN stage_transactions gold_tx ON gold_tx.id = mena_tx.source_batch_id
    AND gold_tx.stage = 'gold'
  JOIN stage_transactions polish_tx ON polish_tx.id = gold_tx.source_batch_id
    AND polish_tx.stage = 'polish'
  WHERE polish_tx.source_batch_id = p_master_batch_id
    AND pack_tx.stage = 'packaging'
    AND pack_tx.transaction_type = 'give'
    AND pack_tx.status = 'completed';

  v_labor_cost := v_labor_cost + v_stage_cost;

  -- 6. Compute total cost and cost per jodi
  v_total_cost := v_metal_cost + v_labor_cost;

  IF v_total_jodis > 0 THEN
    v_cost_per_jodi := ROUND(v_total_cost / v_total_jodis, 2);
  ELSE
    v_cost_per_jodi := 0;
  END IF;

  -- 7. Write back to master batch row
  UPDATE stage_transactions
  SET cost_per_jodi = v_cost_per_jodi,
      updated_at    = NOW()
  WHERE id = p_master_batch_id;

  RETURN v_cost_per_jodi;
END;
$$;

GRANT EXECUTE ON FUNCTION calculate_batch_cost(UUID) TO authenticated;
