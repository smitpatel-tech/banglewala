-- Reset all Karigar Metal Balances to 0 by inserting adjustment records
DO $$
DECLARE
    r RECORD;
    v_balance NUMERIC;
BEGIN
    -- Loop through all active raw_bangles workers
    FOR r IN SELECT id, name FROM workers WHERE worker_type = 'raw_bangles'
    LOOP
        -- Calculate their current metal balance using the existing function
        v_balance := get_karigar_metal_balance(r.id);
        
        -- If the balance is not exactly 0, insert an adjustment to bring it to 0
        IF v_balance != 0 THEN
            INSERT INTO karigar_metal_given (
                worker_id, 
                date, 
                weight_kg, 
                notes
            ) VALUES (
                r.id, 
                CURRENT_DATE, 
                -v_balance,  -- Subtracting the exact balance to reach 0
                'System adjustment to reset metal balance to 0'
            );
            
            RAISE NOTICE 'Adjusted balance for % by % kg', r.name, -v_balance;
        END IF;
    END LOOP;
END $$;
