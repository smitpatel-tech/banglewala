-- ============================================================
-- BATCH NUMBER MIGRATION
-- Adds a sequential batch_number starting from BLT-001.
-- Backfills existing batches.
-- ============================================================

-- 1. Add column to stage_transactions
ALTER TABLE public.stage_transactions ADD COLUMN IF NOT EXISTS batch_number TEXT UNIQUE;

-- 2. Create the sequence table
CREATE TABLE IF NOT EXISTS public.batch_sequence (
    id INT PRIMARY KEY DEFAULT 1,
    prefix CHAR(3) NOT NULL DEFAULT 'BLT',
    seq_val INT NOT NULL DEFAULT 0
);

INSERT INTO public.batch_sequence (id, prefix, seq_val)
VALUES (1, 'BLT', 0)
ON CONFLICT (id) DO NOTHING;

-- 3. Create helper function to increment a 3-letter prefix
CREATE OR REPLACE FUNCTION public.increment_prefix(p_prefix CHAR(3)) 
RETURNS CHAR(3) AS $$
DECLARE
    c1 CHAR := SUBSTRING(p_prefix, 1, 1);
    c2 CHAR := SUBSTRING(p_prefix, 2, 1);
    c3 CHAR := SUBSTRING(p_prefix, 3, 1);
    i1 INT := ascii(c1) - 65;
    i2 INT := ascii(c2) - 65;
    i3 INT := ascii(c3) - 65;
BEGIN
    i3 := i3 + 1;
    IF i3 > 25 THEN
        i3 := 0;
        i2 := i2 + 1;
        IF i2 > 25 THEN
            i2 := 0;
            i1 := i1 + 1;
            IF i1 > 25 THEN
                i1 := 0; 
            END IF;
        END IF;
    END IF;
    
    RETURN chr(i1 + 65) || chr(i2 + 65) || chr(i3 + 65);
END;
$$ LANGUAGE plpgsql;

-- 4. Create trigger function to auto-assign batch_number
CREATE OR REPLACE FUNCTION public.generate_batch_number()
RETURNS TRIGGER AS $$
DECLARE
    curr_prefix CHAR(3);
    curr_val INT;
BEGIN
    IF NEW.stage = 'raw_bangles' AND NEW.transaction_type = 'give' AND NEW.batch_number IS NULL THEN
        -- lock the row for update
        SELECT prefix, seq_val INTO curr_prefix, curr_val FROM public.batch_sequence WHERE id = 1 FOR UPDATE;
        
        curr_val := curr_val + 1;
        
        IF curr_val > 999 THEN
            curr_val := 1;
            curr_prefix := public.increment_prefix(curr_prefix);
        END IF;
        
        -- update the sequence
        UPDATE public.batch_sequence SET prefix = curr_prefix, seq_val = curr_val WHERE id = 1;
        
        NEW.batch_number := curr_prefix || '-' || LPAD(curr_val::text, 3, '0');
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 5. Attach the trigger
DROP TRIGGER IF EXISTS trg_generate_batch_number ON public.stage_transactions;
CREATE TRIGGER trg_generate_batch_number
BEFORE INSERT ON public.stage_transactions
FOR EACH ROW
EXECUTE FUNCTION public.generate_batch_number();

-- 6. Backfill existing batches using AAA sequence
DO $$
DECLARE
    r RECORD;
    curr_prefix CHAR(3) := 'AAA';
    curr_val INT := 0;
BEGIN
    FOR r IN 
        SELECT id FROM public.stage_transactions 
        WHERE stage = 'raw_bangles' AND transaction_type = 'give' AND batch_number IS NULL 
        ORDER BY created_at ASC
    LOOP
        curr_val := curr_val + 1;
        IF curr_val > 999 THEN
            curr_val := 1;
            curr_prefix := public.increment_prefix(curr_prefix);
        END IF;
        
        UPDATE public.stage_transactions 
        SET batch_number = curr_prefix || '-' || LPAD(curr_val::text, 3, '0')
        WHERE id = r.id;
    END LOOP;
END;
$$;

-- 7. Update batch_tracking_view to expose batch_number
DROP VIEW IF EXISTS batch_tracking_view;
CREATE VIEW batch_tracking_view AS
SELECT
    r.id                   AS master_batch_id,
    r.batch_number         AS batch_number,
    r.design_id,
    d.name_en              AS design_name,
    d.photo_url            AS design_image,
    d.design_number        AS design_number,

    -- Raw stage
    r.worker_id            AS raw_worker_id,
    w_r.name               AS raw_worker_name,
    r.status               AS raw_status,
    r.weight_given         AS raw_weight_given,
    r.weight_received      AS raw_weight_received,
    r.rejection_weight_grams AS raw_rejection_weight,
    r.transaction_date     AS raw_given_date,
    r.receive_date         AS raw_receive_date,
    r.target_stage         AS raw_target_stage,

    -- Polish stage
    p.id                   AS polish_batch_id,
    p.worker_id            AS polish_worker_id,
    w_p.name               AS polish_worker_name,
    p.status               AS polish_status,
    p.weight_given         AS polish_weight_given,
    p.weight_received      AS polish_weight_received,
    p.rejection_weight_grams AS polish_rejection_weight,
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
    g.rejection_weight_grams AS gold_rejection_weight,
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
    m.rejection_weight_grams AS mena_rejection_weight,
    m.transaction_date     AS mena_given_date,
    m.receive_date         AS mena_receive_date,
    m.target_stage         AS mena_target_stage,
    m.size_jodi_given      AS mena_size_jodi_given,
    m.size_jodi_received   AS mena_size_jodi_received,
    m.size_weights_given   AS mena_size_weights_given,
    m.size_weights_received AS mena_size_weights_received,

    -- Packaging stage
    pack.id                AS pack_batch_id,
    pack.worker_id         AS pack_worker_id,
    w_pack.name            AS pack_worker_name,
    pack.status            AS pack_status,
    pack.transaction_date  AS pack_given_date,
    pack.receive_date      AS pack_receive_date,
    pack.rejection_weight_grams AS pack_rejection_weight_grams,
    pack.size_rejection_jodi AS pack_size_rejection_jodi,

    (
        SELECT COALESCE(jsonb_agg(
            jsonb_build_object(
                'id', bpe.id,
                'packaging_type_id', bpe.packaging_type_id,
                'worker_id', bpe.worker_id,
                'size_jodi_packaged', bpe.size_jodi_packaged,
                'size_jodi_rejected', bpe.size_jodi_rejected,
                'total_jodis_packaged', bpe.total_jodis_packaged,
                'total_jodis_rejected', bpe.total_jodis_rejected,
                'packaging_date', bpe.packaging_date
            )
        ), '[]'::jsonb)
        FROM batch_packaging_entries bpe
        WHERE bpe.master_batch_id = r.id
    ) AS all_packaging_entries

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
