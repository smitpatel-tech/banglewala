-- We are making the RPC 1000% mathematically bulletproof.
-- Instead of blindly subtracting the weight, it will sum up exactly what was issued
-- to ensure it is impossible to ever deduct double.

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
  v_total_issued NUMERIC;
  v_initial_weight NUMERIC;
BEGIN
  -- Insert the given metal record FIRST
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

  -- If linked to a specific purchase, mathematically recalculate the EXACT available weight based on the real sum
  IF p_purchase_ref_id IS NOT NULL THEN
    -- Get the absolute total weight of the purchase
    SELECT weight_kg INTO v_initial_weight
    FROM metal_purchases
    WHERE id = p_purchase_ref_id
    FOR UPDATE;

    -- Get the exact total of EVERYTHING issued from this purchase lot
    SELECT COALESCE(SUM(weight_kg), 0) INTO v_total_issued
    FROM karigar_metal_given
    WHERE purchase_ref_id = p_purchase_ref_id;

    -- Ensure we don't overdraft
    IF (v_initial_weight - v_total_issued) < 0 THEN
      RAISE EXCEPTION 'Insufficient metal in selected purchase. Cannot overdraft batch.';
    END IF;

    -- Hard-set the available weight to EXACTLY the original minus the total issued
    UPDATE metal_purchases
    SET available_weight_kg = v_initial_weight - v_total_issued
    WHERE id = p_purchase_ref_id;
  END IF;

END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
