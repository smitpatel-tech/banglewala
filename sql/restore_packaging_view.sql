-- ============================================================
-- RESTORE PACKAGING VIEW
-- Run this in the Supabase SQL Editor
-- This restores the batch_tracking_view that was overwritten
-- by the stage skipping migration, bringing back the packaging
-- columns while keeping the target_stages and cost logic intact.
-- ============================================================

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
