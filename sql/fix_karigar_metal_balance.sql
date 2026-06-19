-- Fix get_karigar_metal_balance RPC to properly convert grams to kg
CREATE OR REPLACE FUNCTION public.get_karigar_metal_balance(p_worker_id UUID)
RETURNS NUMERIC AS $$
DECLARE
    v_total_issued NUMERIC := 0;
    v_total_used NUMERIC := 0;
BEGIN
    -- 1. Get total metal issued (in kg)
    SELECT COALESCE(SUM(weight_kg), 0) INTO v_total_issued
    FROM public.karigar_metal_given
    WHERE worker_id = p_worker_id;

    -- 2. Get total work given (in grams, convert to kg)
    SELECT COALESCE(SUM(weight_given), 0) / 1000.0 INTO v_total_used
    FROM public.stage_transactions
    WHERE worker_id = p_worker_id
      AND stage = 'raw_bangles'
      AND transaction_type = 'give'
      AND status != 'cancelled';

    -- Return balance in kg
    RETURN v_total_issued - v_total_used;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
