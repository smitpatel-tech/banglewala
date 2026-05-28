CREATE OR REPLACE VIEW batch_tracking_view AS
SELECT 
    r.id AS master_batch_id,
    r.design_id,
    d.name_en AS design_name,
    d.photo_url AS design_image,
    
    r.worker_id AS raw_worker_id,
    w_r.name AS raw_worker_name,
    r.status AS raw_status,
    r.weight_given AS raw_weight_given,
    r.weight_received AS raw_weight_received,
    r.transaction_date AS raw_given_date,
    r.receive_date AS raw_receive_date,
    
    p.id AS polish_batch_id,
    p.worker_id AS polish_worker_id,
    w_p.name AS polish_worker_name,
    p.status AS polish_status,
    p.weight_given AS polish_weight_given,
    p.weight_received AS polish_weight_received,
    p.transaction_date AS polish_given_date,
    p.receive_date AS polish_receive_date,
    
    g.id AS gold_batch_id,
    g.worker_id AS gold_worker_id,
    w_g.name AS gold_worker_name,
    g.status AS gold_status,
    g.weight_given AS gold_weight_given,
    g.weight_received AS gold_weight_received,
    g.transaction_date AS gold_given_date,
    g.receive_date AS gold_receive_date,
    
    m.id AS mena_batch_id,
    m.worker_id AS mena_worker_id,
    w_m.name AS mena_worker_name,
    m.status AS mena_status,
    m.weight_given AS mena_weight_given,
    m.weight_received AS mena_weight_received,
    m.transaction_date AS mena_given_date,
    m.receive_date AS mena_receive_date
    
FROM stage_transactions r
LEFT JOIN designs d ON r.design_id = d.id
LEFT JOIN workers w_r ON r.worker_id = w_r.id
LEFT JOIN stage_transactions p ON p.source_batch_id = r.id AND p.stage = 'polish' AND p.transaction_type = 'give'
LEFT JOIN workers w_p ON p.worker_id = w_p.id
LEFT JOIN stage_transactions g ON g.source_batch_id = p.id AND g.stage = 'gold' AND g.transaction_type = 'give'
LEFT JOIN workers w_g ON g.worker_id = w_g.id
LEFT JOIN stage_transactions m ON m.source_batch_id = g.id AND m.stage = 'mena' AND m.transaction_type = 'give'
LEFT JOIN workers w_m ON m.worker_id = w_m.id
WHERE r.stage = 'raw_bangles' AND r.transaction_type = 'give';
