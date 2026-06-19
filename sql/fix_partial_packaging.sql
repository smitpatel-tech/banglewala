-- ============================================================
-- FIX PARTIAL PACKAGING
-- Run this in the Supabase SQL Editor.
--
-- Updates complete_packaging so it no longer automatically moves
-- the batch to 'inventory'. The batch stays in packaging until
-- explicitly moved via the "Move to Stock" button in the app.
-- ============================================================

CREATE OR REPLACE FUNCTION public.complete_packaging(
  p_pack_tx_id             UUID,
  p_total_rejection_weight NUMERIC,
  p_size_rejection_jodi    JSONB,
  p_date                   TIMESTAMPTZ,
  p_entries                JSONB
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_entry  JSONB;
  v_mena_id UUID;
BEGIN
  -- 1. Mark the packaging transaction as completed (NO target_stage change)
  UPDATE stage_transactions
  SET status                 = 'completed',
      receive_date           = p_date,
      rejection_weight_grams = p_total_rejection_weight,
      size_rejection_jodi    = p_size_rejection_jodi
  WHERE id = p_pack_tx_id
  RETURNING source_batch_id INTO v_mena_id;

  -- 2. Update each batch_packaging_entry with its rejection data
  FOR v_entry IN SELECT * FROM jsonb_array_elements(p_entries)
  LOOP
    UPDATE batch_packaging_entries
    SET size_jodi_rejected   = (v_entry->>'size_jodi_rejected')::JSONB,
        total_jodis_rejected = (v_entry->>'total_jodis_rejected')::NUMERIC
    WHERE id = (v_entry->>'id')::UUID;
  END LOOP;
  -- NOTE: Mena target_stage remains 'packaging' until the user
  -- explicitly clicks "Move to Stock" (calls move_batch_to_inventory).
END;
$$;


-- ============================================================
-- NEW RPC: move_batch_to_inventory
-- Called from the app when the user clicks "Move to Stock"
-- on a batch in the Packaging stage.
-- ============================================================

CREATE OR REPLACE FUNCTION public.move_batch_to_inventory(
  p_mena_entry_ids  UUID[]
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  UPDATE stage_transactions
  SET target_stage = 'inventory', updated_at = NOW()
  WHERE id = ANY(p_mena_entry_ids);
END;
$$;
