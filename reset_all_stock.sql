-- This script will safely reset all your Karigar Metal Balances to 0 
-- and set all your Metal Purchase Stocks (Total and Available) to 0.

DO $$
DECLARE
    r RECORD;
    v_balance NUMERIC;
BEGIN
    -- 1. Reset all Karigar Metal Balances to 0
    FOR r IN SELECT id, name FROM workers WHERE worker_type = 'raw_bangles'
    LOOP
        -- Calculate their current metal balance
        v_balance := get_karigar_metal_balance(r.id);
        
        -- Insert an adjustment to bring it to exactly 0
        IF v_balance != 0 THEN
            INSERT INTO karigar_metal_given (
                worker_id, 
                date, 
                weight_kg, 
                notes
            ) VALUES (
                r.id, 
                CURRENT_DATE, 
                -v_balance,  
                'System reset: Setting balance to 0'
            );
        END IF;
    END LOOP;

    -- 2. Zero out all Metal Purchases (Stock)
    UPDATE metal_purchases
    SET 
      weight_kg = 0, 
      available_weight_kg = 0;
    
END $$;
