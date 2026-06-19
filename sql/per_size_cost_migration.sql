-- ============================================================
-- PER-SIZE COST PER JODI MIGRATION
-- Run this in the Supabase SQL Editor
-- ============================================================

-- ── Step 1: Add cost_per_jodi_by_size column ─────────────────────────────────
ALTER TABLE stage_transactions
  ADD COLUMN IF NOT EXISTS cost_per_jodi_by_size JSONB DEFAULT '{}'::jsonb;

-- ── Step 2: Recreate batch_tracking_view to expose new column ─────────────────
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
    r.cost_per_jodi_by_size      AS cost_per_jodi_by_size,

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

-- ── Step 3: Create calculate_batch_cost_by_size RPC ──────────────────────────
-- Calculates the manufacturing cost per jodi INDIVIDUALLY for each bangle size.
--
-- For each size s:
--   cost_per_jodi[s] = (metal_cost[s] + labor_cost[s]) / jodis_received[s]
--
-- Metal cost per size:
--   metal_rate_per_gram * size_weight_given[s]
--   (weight is taken from the first downstream stage with size_weights_given data)
--
-- Labor cost per size:
--   Polish/Gold (weight-based): proportional share of stage labor by weight
--   Mena (jodi-based): size_jodi_received[s] * rate_per_jodi
--   Packaging: proportional share by mena jodi distribution
--
-- Also updates the overall cost_per_jodi (weighted average) and writes
-- cost_per_jodi_by_size JSONB to the master batch row.

CREATE OR REPLACE FUNCTION calculate_batch_cost_by_size(p_master_batch_id UUID)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_raw               stage_transactions%ROWTYPE;
  v_metal_rate        NUMERIC := 0;
  v_result            JSONB := '{}'::jsonb;
  v_total_cost        NUMERIC := 0;
  v_total_jodis       NUMERIC := 0;
  v_cost_per_jodi     NUMERIC := 0;

  -- Per-size accumulators (as JSONB)
  v_size_metal_cost   JSONB := '{}'::jsonb;
  v_size_labor_cost   JSONB := '{}'::jsonb;
  v_size_total_cost   JSONB := '{}'::jsonb;
  v_size_jodis        JSONB := '{}'::jsonb;

  -- Temp
  v_size_key          TEXT;
  v_weight            NUMERIC;
  v_total_weight      NUMERIC;
  v_labor             NUMERIC;
  v_stage_rate        NUMERIC;
  v_stage_amount      NUMERIC;
  v_jodi              NUMERIC;
  v_total_stage_weight NUMERIC;
  v_proportional      NUMERIC;

  -- Recursive CTE results
  v_tx                RECORD;

  -- First downstream size weight map for metal cost allocation
  v_first_size_weights  JSONB := NULL;
BEGIN
  -- 1. Fetch master (raw) row
  SELECT * INTO v_raw
  FROM stage_transactions
  WHERE id = p_master_batch_id
    AND stage = 'raw_bangles'
    AND transaction_type = 'give';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Master batch % not found', p_master_batch_id;
  END IF;

  v_metal_rate := COALESCE(v_raw.metal_rate_per_gram, 0);

  -- ── 2. Collect all descendant transactions via recursive CTE ─────────────
  --    We walk the full batch tree in stage order.

  -- 2a. Find the first stage that has size_weights_given (to allocate metal)
  SELECT st.size_weights_given INTO v_first_size_weights
  FROM stage_transactions st
  WHERE st.source_batch_id = p_master_batch_id
    AND st.transaction_type = 'give'
    AND st.size_weights_given IS NOT NULL
    AND st.size_weights_given != '{}'::jsonb
  ORDER BY st.transaction_date ASC
  LIMIT 1;

  -- If still null, check second level down (for batches that skipped Polish)
  IF v_first_size_weights IS NULL THEN
    SELECT st2.size_weights_given INTO v_first_size_weights
    FROM stage_transactions st1
    JOIN stage_transactions st2 ON st2.source_batch_id = st1.id
    WHERE st1.source_batch_id = p_master_batch_id
      AND st1.transaction_type = 'give'
      AND st2.size_weights_given IS NOT NULL
      AND st2.size_weights_given != '{}'::jsonb
    ORDER BY st2.transaction_date ASC
    LIMIT 1;
  END IF;

  -- 2b. Compute metal cost per size from the first size_weights_given
  IF v_first_size_weights IS NOT NULL AND v_metal_rate > 0 AND v_raw.weight_given IS NOT NULL THEN
    FOR v_size_key, v_weight IN
      SELECT key, value::NUMERIC
      FROM jsonb_each_text(v_first_size_weights)
    LOOP
      v_size_metal_cost := jsonb_set(
        v_size_metal_cost,
        ARRAY[v_size_key],
        to_jsonb(ROUND(v_metal_rate * v_weight, 4))
      );
    END LOOP;
  ELSIF v_metal_rate > 0 AND v_raw.weight_given IS NOT NULL THEN
    -- No size weight data — metal cost stays at batch level (can't split)
    NULL;
  END IF;

  -- ── 3. Process each stage transaction in the batch tree ──────────────────
  FOR v_tx IN
    WITH RECURSIVE batch_tree AS (
      SELECT
        id, stage, transaction_type, status,
        weight_received, rate, jodi_received, amount_payable,
        size_weights_given, size_weights_received,
        size_jodi_given, size_jodi_received
      FROM stage_transactions
      WHERE id = p_master_batch_id
      UNION ALL
      SELECT
        st.id, st.stage, st.transaction_type, st.status,
        st.weight_received, st.rate, st.jodi_received, st.amount_payable,
        st.size_weights_given, st.size_weights_received,
        st.size_jodi_given, st.size_jodi_received
      FROM stage_transactions st
      INNER JOIN batch_tree bt ON st.source_batch_id = bt.id
    )
    SELECT * FROM batch_tree
    WHERE transaction_type = 'give'
      AND status = 'completed'
  LOOP
    -- ── Polish and Gold: weight-based labor ────────────────────────────────
    IF v_tx.stage IN ('polish', 'gold') THEN
      v_stage_rate := COALESCE(v_tx.rate, 0);
      IF v_stage_rate = 0 AND v_tx.amount_payable IS NOT NULL THEN
        -- Use amount_payable directly, split by weight proportion
        v_stage_amount := v_tx.amount_payable;
      ELSIF v_tx.weight_received IS NOT NULL THEN
        v_stage_amount := (v_tx.weight_received / 1000.0) * v_stage_rate;
      ELSE
        v_stage_amount := 0;
      END IF;

      IF v_stage_amount > 0 THEN
        -- Split by size_weights_received if available, else by size_weights_given
        DECLARE
          v_size_weight_map JSONB;
          v_total_sz_weight NUMERIC := 0;
        BEGIN
          v_size_weight_map := COALESCE(
            NULLIF(v_tx.size_weights_received, '{}'::jsonb),
            NULLIF(v_tx.size_weights_given,    '{}'::jsonb)
          );

          IF v_size_weight_map IS NOT NULL THEN
            -- Compute total weight from the map
            SELECT COALESCE(SUM(val::NUMERIC), 0)
            INTO v_total_sz_weight
            FROM jsonb_each_text(v_size_weight_map) AS t(key, val);

            IF v_total_sz_weight > 0 THEN
              FOR v_size_key, v_weight IN
                SELECT key, value::NUMERIC FROM jsonb_each_text(v_size_weight_map)
              LOOP
                v_proportional := (v_weight / v_total_sz_weight) * v_stage_amount;
                v_size_labor_cost := jsonb_set(
                  v_size_labor_cost,
                  ARRAY[v_size_key],
                  to_jsonb(ROUND(
                    COALESCE((v_size_labor_cost->>v_size_key)::NUMERIC, 0) + v_proportional,
                    4
                  ))
                );
              END LOOP;
            END IF;
          END IF;
        END;
      END IF;
    END IF;

    -- ── Mena: jodi-based labor ─────────────────────────────────────────────
    IF v_tx.stage = 'mena' THEN
      v_stage_rate   := COALESCE(v_tx.rate, 0);
      v_stage_amount := COALESCE(v_tx.amount_payable, 0);

      DECLARE
        v_mena_jodi_map JSONB;
        v_total_mena_jodis NUMERIC := 0;
      BEGIN
        -- Prefer size_jodi_received (final count), fall back to size_jodi_given
        v_mena_jodi_map := COALESCE(
          NULLIF(v_tx.size_jodi_received, '{}'::jsonb),
          NULLIF(v_tx.size_jodi_given,    '{}'::jsonb)
        );

        IF v_mena_jodi_map IS NOT NULL THEN
          SELECT COALESCE(SUM(val::NUMERIC), 0)
          INTO v_total_mena_jodis
          FROM jsonb_each_text(v_mena_jodi_map) AS t(key, val);

          FOR v_size_key, v_jodi IN
            SELECT key, value::NUMERIC FROM jsonb_each_text(v_mena_jodi_map)
          LOOP
            -- Accumulate jodis per size
            v_size_jodis := jsonb_set(
              v_size_jodis,
              ARRAY[v_size_key],
              to_jsonb(ROUND(
                COALESCE((v_size_jodis->>v_size_key)::NUMERIC, 0) + v_jodi,
                0
              ))
            );

            -- Mena labor: per-jodi rate or proportional amount
            IF v_stage_rate > 0 THEN
              v_proportional := v_jodi * v_stage_rate;
            ELSIF v_stage_amount > 0 AND v_total_mena_jodis > 0 THEN
              v_proportional := (v_jodi / v_total_mena_jodis) * v_stage_amount;
            ELSE
              v_proportional := 0;
            END IF;

            v_size_labor_cost := jsonb_set(
              v_size_labor_cost,
              ARRAY[v_size_key],
              to_jsonb(ROUND(
                COALESCE((v_size_labor_cost->>v_size_key)::NUMERIC, 0) + v_proportional,
                4
              ))
            );
          END LOOP;
        END IF;
      END;
    END IF;

    -- ── Packaging: jodi-based, split proportionally by mena distribution ───
    IF v_tx.stage = 'packaging' THEN
      v_stage_rate   := COALESCE(v_tx.rate, 0);
      v_stage_amount := COALESCE(v_tx.amount_payable, 0);

      IF v_stage_rate > 0 AND v_tx.jodi_received IS NOT NULL THEN
        v_stage_amount := v_tx.jodi_received * v_stage_rate;
      END IF;

      IF v_stage_amount > 0 AND v_total_jodis > 0 THEN
        -- Will be split proportionally after we know total jodis — defer to step 4
        NULL;
      END IF;
    END IF;
  END LOOP;

  -- ── 4. Handle packaging labor proportionally (split by mena jodis) ───────
  DECLARE
    v_total_pack_labor NUMERIC := 0;
    v_total_mena_j     NUMERIC := 0;
    v_pack_tx          RECORD;
  BEGIN
    -- Sum all packaging labor
    FOR v_pack_tx IN
      WITH RECURSIVE batch_tree AS (
        SELECT id, stage, transaction_type, status, jodi_received, rate, amount_payable
        FROM stage_transactions WHERE id = p_master_batch_id
        UNION ALL
        SELECT st.id, st.stage, st.transaction_type, st.status, st.jodi_received, st.rate, st.amount_payable
        FROM stage_transactions st INNER JOIN batch_tree bt ON st.source_batch_id = bt.id
      )
      SELECT * FROM batch_tree
      WHERE stage = 'packaging' AND transaction_type = 'give' AND status = 'completed'
    LOOP
      IF v_pack_tx.amount_payable IS NOT NULL THEN
        v_total_pack_labor := v_total_pack_labor + v_pack_tx.amount_payable;
      ELSIF v_pack_tx.jodi_received IS NOT NULL AND v_pack_tx.rate IS NOT NULL THEN
        v_total_pack_labor := v_total_pack_labor + (v_pack_tx.jodi_received * v_pack_tx.rate);
      END IF;
    END LOOP;

    -- Compute total mena jodis from v_size_jodis accumulator
    SELECT COALESCE(SUM(val::NUMERIC), 0)
    INTO v_total_mena_j
    FROM jsonb_each_text(v_size_jodis) AS t(key, val);

    -- Split packaging labor by mena size proportion
    IF v_total_pack_labor > 0 AND v_total_mena_j > 0 THEN
      FOR v_size_key, v_jodi IN
        SELECT key, value::NUMERIC FROM jsonb_each_text(v_size_jodis)
      LOOP
        v_proportional := (v_jodi / v_total_mena_j) * v_total_pack_labor;
        v_size_labor_cost := jsonb_set(
          v_size_labor_cost,
          ARRAY[v_size_key],
          to_jsonb(ROUND(
            COALESCE((v_size_labor_cost->>v_size_key)::NUMERIC, 0) + v_proportional,
            4
          ))
        );
      END LOOP;
    END IF;
  END;

  -- ── 5. Merge metal + labor per size → total cost per size ─────────────────
  -- Collect all known size keys
  DECLARE
    v_all_sizes TEXT[];
    v_metal     NUMERIC;
    v_labor     NUMERIC;
    v_jodis_s   NUMERIC;
    v_cpj       NUMERIC;
  BEGIN
    SELECT array_agg(DISTINCT key)
    INTO v_all_sizes
    FROM (
      SELECT key FROM jsonb_object_keys(v_size_metal_cost) AS t(key)
      UNION
      SELECT key FROM jsonb_object_keys(v_size_labor_cost) AS t(key)
      UNION
      SELECT key FROM jsonb_object_keys(v_size_jodis)      AS t(key)
    ) combined;

    IF v_all_sizes IS NULL THEN
      v_all_sizes := ARRAY[]::TEXT[];
    END IF;

    v_total_cost  := 0;
    v_total_jodis := 0;

    FOREACH v_size_key IN ARRAY v_all_sizes
    LOOP
      v_metal   := COALESCE((v_size_metal_cost->>v_size_key)::NUMERIC, 0);
      v_labor   := COALESCE((v_size_labor_cost->>v_size_key)::NUMERIC, 0);
      v_jodis_s := COALESCE((v_size_jodis->>v_size_key)::NUMERIC, 0);

      v_size_total_cost := jsonb_set(
        v_size_total_cost,
        ARRAY[v_size_key],
        to_jsonb(ROUND(v_metal + v_labor, 4))
      );

      v_total_cost  := v_total_cost  + v_metal + v_labor;
      v_total_jodis := v_total_jodis + v_jodis_s;

      IF v_jodis_s > 0 THEN
        v_cpj := ROUND((v_metal + v_labor) / v_jodis_s, 2);
        v_result := jsonb_set(v_result, ARRAY[v_size_key], to_jsonb(v_cpj));
      END IF;
    END LOOP;
  END;

  -- ── 6. Compute overall cost_per_jodi (weighted average) ──────────────────
  IF v_total_jodis > 0 THEN
    v_cost_per_jodi := ROUND(v_total_cost / v_total_jodis, 2);
  ELSE
    v_cost_per_jodi := 0;
  END IF;

  -- ── 7. Write back to master batch row ─────────────────────────────────────
  UPDATE stage_transactions
  SET
    cost_per_jodi_by_size = v_result,
    cost_per_jodi         = CASE WHEN v_cost_per_jodi > 0 THEN v_cost_per_jodi ELSE cost_per_jodi END,
    updated_at            = NOW()
  WHERE id = p_master_batch_id;

  RETURN v_result;
END;
$$;

GRANT EXECUTE ON FUNCTION calculate_batch_cost_by_size(UUID) TO authenticated;

-- ── Step 4: Back-calculate all existing completed batches ──────────────────────
-- Run this AFTER the above to populate historical data.
-- SELECT calculate_batch_cost_by_size(id)
-- FROM stage_transactions
-- WHERE stage = 'raw_bangles'
--   AND transaction_type = 'give'
--   AND status = 'completed';
