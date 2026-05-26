-- 1. Add available_weight_kg to metal_purchases if it does not exist
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 
    FROM information_schema.columns 
    WHERE table_name = 'metal_purchases' 
    AND column_name = 'available_weight_kg'
  ) THEN
    ALTER TABLE metal_purchases ADD COLUMN available_weight_kg NUMERIC(10,3);
  END IF;
END $$;

-- 2. Backfill available_weight_kg with weight_kg if it's null
UPDATE metal_purchases 
SET available_weight_kg = weight_kg 
WHERE available_weight_kg IS NULL;

-- 3. Calculate and update the correct available weight by subtracting already issued metal
UPDATE metal_purchases mp
SET available_weight_kg = mp.weight_kg - COALESCE(
  (
    SELECT SUM(weight_kg) 
    FROM karigar_metal_given kmg 
    WHERE kmg.purchase_ref_id = mp.id
  ), 
  0
);

-- 4. Create an atomic RPC to issue metal to a karigar and decrement the stock automatically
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
    -- Check available weight
    SELECT available_weight_kg INTO v_available
    FROM metal_purchases
    WHERE id = p_purchase_ref_id
    FOR UPDATE;

    IF v_available < p_weight_kg THEN
      RAISE EXCEPTION 'Insufficient metal in selected purchase. Available: %, Requested: %', v_available, p_weight_kg;
    END IF;

    -- Deduct weight
    UPDATE metal_purchases
    SET available_weight_kg = available_weight_kg - p_weight_kg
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
