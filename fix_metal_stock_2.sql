-- Fix any purchases that were created recently and have a NULL available_weight_kg
UPDATE metal_purchases 
SET available_weight_kg = weight_kg 
WHERE available_weight_kg IS NULL;

-- Update the RPC to be completely bulletproof against NULLs
CREATE OR REPLACE FUNCTION issue_metal_to_karigar(
  p_id UUID,
  p_worker_id UUID,
  p_date DATE,
  p_weight_kg NUMERIC,
  p_purchase_ref_id UUID,
  p_notes TEXT,
  p_created_by UUID
) RETURNS VOID AS $$
DECLARE
  v_available NUMERIC;
BEGIN
  -- If linked to a specific purchase, check and update the available weight
  IF p_purchase_ref_id IS NOT NULL THEN
    -- Check available weight (coalesce to weight_kg just in case)
    SELECT COALESCE(available_weight_kg, weight_kg) INTO v_available
    FROM metal_purchases
    WHERE id = p_purchase_ref_id
    FOR UPDATE;

    IF v_available < p_weight_kg THEN
      RAISE EXCEPTION 'Insufficient metal in selected purchase. Available: %, Requested: %', v_available, p_weight_kg;
    END IF;

    -- Deduct weight
    UPDATE metal_purchases
    SET available_weight_kg = COALESCE(available_weight_kg, weight_kg) - p_weight_kg
    WHERE id = p_purchase_ref_id;
  END IF;

  -- Insert the given metal record
  INSERT INTO karigar_metal_given (
    id, worker_id, date, weight_kg, purchase_ref_id, notes, created_by
  ) VALUES (
    COALESCE(p_id, gen_random_uuid()),
    p_worker_id,
    p_date,
    p_weight_kg,
    p_purchase_ref_id,
    p_notes,
    p_created_by
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
