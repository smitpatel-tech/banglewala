-- ============================================================
-- FIX: manufacturing stock missing & avg cost calculation
-- Run this in the Supabase SQL Editor
-- ============================================================

DROP VIEW IF EXISTS batch_tracking_view;

CREATE VIEW batch_tracking_view AS
SELECT
    r.id                         AS master_batch_id,
    r.design_id,
    d.name_en                    AS design_name,
    d.photo_url                  AS design_image,
    d.design_number              AS design_number,

    -- Raw stage
    r.worker_id                  AS raw_worker_id,
    w_r.name                     AS raw_worker_name,
    r.status                     AS raw_status,
    r.weight_given               AS raw_weight_given,
    r.weight_received            AS raw_weight_received,
    r.rejection_weight_grams     AS raw_rejection_weight,
    r.transaction_date           AS raw_given_date,
    r.receive_date               AS raw_receive_date,
    r.target_stage               AS raw_target_stage,
    r.metal_rate_per_gram        AS raw_metal_rate_per_gram,
    r.cost_per_jodi              AS cost_per_jodi,

    -- Polish stage
    p.id                         AS polish_batch_id,
    p.worker_id                  AS polish_worker_id,
    w_p.name                     AS polish_worker_name,
    p.status                     AS polish_status,
    p.weight_given               AS polish_weight_given,
    p.weight_received            AS polish_weight_received,
    p.rejection_weight_grams     AS polish_rejection_weight,
    p.transaction_date           AS polish_given_date,
    p.receive_date               AS polish_receive_date,
    p.target_stage               AS polish_target_stage,

    -- Gold stage
    g.id                         AS gold_batch_id,
    g.worker_id                  AS gold_worker_id,
    w_g.name                     AS gold_worker_name,
    g.status                     AS gold_status,
    g.weight_given               AS gold_weight_given,
    g.weight_received            AS gold_weight_received,
    g.rejection_weight_grams     AS gold_rejection_weight,
    g.transaction_date           AS gold_given_date,
    g.receive_date               AS gold_receive_date,
    g.target_stage               AS gold_target_stage,

    -- Mena stage
    m.id                         AS mena_batch_id,
    m.worker_id                  AS mena_worker_id,
    w_m.name                     AS mena_worker_name,
    m.status                     AS mena_status,
    m.weight_given               AS mena_weight_given,
    m.weight_received            AS mena_weight_received,
    m.rejection_weight_grams     AS mena_rejection_weight,
    m.transaction_date           AS mena_given_date,
    m.receive_date               AS mena_receive_date,
    m.target_stage               AS mena_target_stage,
    m.size_jodi_given            AS mena_size_jodi_given,
    m.size_jodi_received         AS mena_size_jodi_received,
    m.size_weights_given         AS mena_size_weights_given,
    m.size_weights_received      AS mena_size_weights_received,

    -- Packaging stage
    pack.id                      AS pack_batch_id,
    pack.worker_id               AS pack_worker_id,
    w_pack.name                  AS pack_worker_name,
    pack.status                  AS pack_status,
    pack.transaction_date        AS pack_given_date,
    pack.receive_date            AS pack_receive_date,
    pack.rejection_weight_grams  AS pack_rejection_weight_grams,
    pack.size_rejection_jodi     AS pack_size_rejection_jodi

FROM stage_transactions r
LEFT JOIN designs  d    ON r.design_id   = d.id
LEFT JOIN workers  w_r  ON r.worker_id   = w_r.id
LEFT JOIN stage_transactions p
    ON p.stage = 'polish' AND p.transaction_type = 'give'
    AND p.source_batch_id = r.id
LEFT JOIN workers  w_p  ON p.worker_id   = w_p.id
LEFT JOIN stage_transactions g
    ON g.stage = 'gold' AND g.transaction_type = 'give'
    AND (g.source_batch_id = p.id OR g.source_batch_id = r.id)
LEFT JOIN workers  w_g  ON g.worker_id   = w_g.id
LEFT JOIN stage_transactions m
    ON m.stage = 'mena' AND m.transaction_type = 'give'
    AND (m.source_batch_id = g.id OR m.source_batch_id = p.id OR m.source_batch_id = r.id)
LEFT JOIN workers  w_m  ON m.worker_id   = w_m.id
LEFT JOIN stage_transactions pack
    ON pack.stage = 'packaging' AND pack.transaction_type = 'give'
    AND (pack.source_batch_id = m.id OR pack.source_batch_id = g.id OR pack.source_batch_id = p.id OR pack.source_batch_id = r.id)
LEFT JOIN workers  w_pack  ON pack.worker_id   = w_pack.id
WHERE r.stage = 'raw_bangles'
  AND r.transaction_type = 'give';


-- ============================================================
-- CREATE calculation function correctly
-- ============================================================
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

  -- 2. Metal cost
  IF v_raw.metal_rate_per_gram IS NOT NULL AND v_raw.weight_given IS NOT NULL THEN
    v_metal_cost := v_raw.metal_rate_per_gram * v_raw.weight_given;
  END IF;

  -- 3. Calculate total labor cost using a recursive CTE to find ALL descendant transactions
  WITH RECURSIVE batch_tree AS (
    SELECT id, stage, transaction_type, status, weight_received, rate, jodi_received, amount_payable, size_jodi_received
    FROM stage_transactions
    WHERE id = p_master_batch_id
    UNION ALL
    SELECT st.id, st.stage, st.transaction_type, st.status, st.weight_received, st.rate, st.jodi_received, st.amount_payable, st.size_jodi_received
    FROM stage_transactions st
    INNER JOIN batch_tree bt ON st.source_batch_id = bt.id
  )
  SELECT COALESCE(SUM(
    CASE 
      -- Polish, Gold, Raw: weight based
      WHEN stage IN ('raw_bangles', 'polish', 'gold') AND status = 'completed' THEN
        COALESCE((weight_received / 1000.0) * rate, 0)
      -- Mena, Packaging: jodi or amount based
      WHEN stage IN ('mena', 'packaging') AND status = 'completed' THEN
        COALESCE(amount_payable, COALESCE(jodi_received * rate, 0))
      ELSE 0
    END
  ), 0) INTO v_labor_cost
  FROM batch_tree
  WHERE transaction_type = 'give';

  -- 4. Get total jodis received (from mena)
  WITH RECURSIVE batch_tree AS (
    SELECT id, stage, transaction_type, status, jodi_received, size_jodi_received
    FROM stage_transactions
    WHERE id = p_master_batch_id
    UNION ALL
    SELECT st.id, st.stage, st.transaction_type, st.status, st.jodi_received, st.size_jodi_received
    FROM stage_transactions st
    INNER JOIN batch_tree bt ON st.source_batch_id = bt.id
  )
  SELECT COALESCE(SUM(
      CASE 
        WHEN jodi_received IS NOT NULL AND jodi_received > 0 THEN jodi_received::NUMERIC
        ELSE (SELECT COALESCE(SUM(value::NUMERIC), 0) FROM jsonb_each_text(COALESCE(size_jodi_received, '{}'::jsonb)))
      END
  ), 0) INTO v_total_jodis
  FROM batch_tree
  WHERE stage = 'mena' AND status = 'completed' AND transaction_type = 'give';

  -- 5. Compute total cost and cost per jodi
  v_total_cost := v_metal_cost + v_labor_cost;

  IF v_total_jodis > 0 THEN
    v_cost_per_jodi := ROUND(v_total_cost / v_total_jodis, 2);
  ELSE
    v_cost_per_jodi := 0;
  END IF;

  -- 6. Write back to master batch row
  UPDATE stage_transactions
  SET cost_per_jodi = v_cost_per_jodi,
      updated_at    = NOW()
  WHERE id = p_master_batch_id;

  RETURN v_cost_per_jodi;
END;
$$;
