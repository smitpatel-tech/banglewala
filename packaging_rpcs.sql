-- ============================================================
-- RPC: start_packaging
-- Starts the packaging stage for a batch. Creates a give transaction
-- and multiple batch packaging entries.
-- ============================================================

CREATE OR REPLACE FUNCTION start_packaging(
    p_master_batch_id UUID,
    p_source_mena_id UUID,
    p_worker_id UUID,
    p_user_id UUID,
    p_date DATE,
    p_entries JSONB
) RETURNS void AS $$
DECLARE
    v_pack_tx_id UUID;
    v_entry JSONB;
BEGIN
    -- 1. Create packaging give transaction
    INSERT INTO stage_transactions (
        source_batch_id,
        worker_id,
        stage,
        transaction_type,
        transaction_date,
        status,
        created_by
    ) VALUES (
        p_source_mena_id,
        p_worker_id,
        'packaging',
        'give',
        p_date,
        'active',
        p_user_id
    ) RETURNING id INTO v_pack_tx_id;

    -- 2. Insert batch packaging entries
    FOR v_entry IN SELECT * FROM jsonb_array_elements(p_entries)
    LOOP
        INSERT INTO batch_packaging_entries (
            master_batch_id,
            packaging_type_id,
            worker_id,
            size_jodi_packaged,
            size_jodi_rejected,
            total_jodis_packaged,
            total_jodis_rejected,
            packaging_date,
            created_by
        ) VALUES (
            p_master_batch_id,
            (v_entry->>'packaging_type_id')::UUID,
            p_worker_id,
            (v_entry->>'size_jodi_packaged')::JSONB,
            '{}'::JSONB,
            (v_entry->>'total_jodis_packaged')::NUMERIC,
            0,
            p_date,
            p_user_id
        );
    END LOOP;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;


-- ============================================================
-- RPC: complete_packaging
-- Completes the packaging stage. Updates packaging entries with rejections,
-- sets transaction to completed and target stage to inventory.
-- ============================================================

CREATE OR REPLACE FUNCTION complete_packaging(
    p_pack_tx_id UUID,
    p_total_rejection_weight NUMERIC,
    p_size_rejection_jodi JSONB,
    p_date TIMESTAMP WITH TIME ZONE,
    p_entries JSONB
) RETURNS void AS $$
DECLARE
    v_entry JSONB;
    v_mena_id UUID;
BEGIN
    -- 1. Update the stage_transactions
    UPDATE stage_transactions
    SET status = 'completed',
        receive_date = p_date,
        rejection_weight_grams = p_total_rejection_weight,
        size_rejection_jodi = p_size_rejection_jodi,
        target_stage = 'inventory'
    WHERE id = p_pack_tx_id
    RETURNING source_batch_id INTO v_mena_id;

    -- 2. Update the batch_packaging_entries
    FOR v_entry IN SELECT * FROM jsonb_array_elements(p_entries)
    LOOP
        UPDATE batch_packaging_entries
        SET size_jodi_rejected = (v_entry->>'size_jodi_rejected')::JSONB,
            total_jodis_rejected = (v_entry->>'total_jodis_rejected')::NUMERIC
        WHERE id = (v_entry->>'id')::UUID;
    END LOOP;

    -- 3. Also update mena target stage to packaging
    UPDATE stage_transactions
    SET target_stage = 'packaging'
    WHERE id = v_mena_id;

END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================
-- RPC: cancel_packaging
-- Cancels an active packaging transaction and deletes its entries.
-- ============================================================

CREATE OR REPLACE FUNCTION cancel_packaging(
    p_pack_tx_id UUID,
    p_user_id UUID,
    p_entry_ids UUID[]
) RETURNS void AS $$
DECLARE
    v_role TEXT;
BEGIN
    SELECT role INTO v_role FROM profiles WHERE id = p_user_id;
    IF v_role != 'owner' THEN
        RAISE EXCEPTION 'Only the owner can cancel packaging assignments';
    END IF;

    UPDATE stage_transactions
    SET status = 'cancelled', updated_at = NOW()
    WHERE id = p_pack_tx_id
      AND stage = 'packaging'
      AND transaction_type = 'give'
      AND status = 'active';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Packaging assignment not found or cannot be cancelled';
    END IF;

    DELETE FROM batch_packaging_entries
    WHERE id = ANY(p_entry_ids);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
