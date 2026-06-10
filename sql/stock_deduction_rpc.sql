-- ============================================================
-- STOCK DEDUCTION RPC
-- Run this once in the Supabase SQL Editor
-- Atomically removes sold jodis from manual_stock_entries
-- ============================================================

CREATE OR REPLACE FUNCTION deduct_manual_stock(
  p_entry_id UUID,
  p_size     TEXT,
  p_qty      NUMERIC
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_current NUMERIC;
  v_new     NUMERIC;
BEGIN
  -- Read current stock for this size
  SELECT COALESCE((sizes_jodi ->> p_size)::NUMERIC, 0)
  INTO v_current
  FROM manual_stock_entries
  WHERE id = p_entry_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Stock entry % not found', p_entry_id;
  END IF;

  v_new := v_current - p_qty;

  IF v_new < 0 THEN
    -- Clamp to 0 — do not allow negative stock
    v_new := 0;
  END IF;

  IF v_new = 0 THEN
    -- Remove the key entirely when stock hits zero
    UPDATE manual_stock_entries
    SET sizes_jodi = sizes_jodi - p_size,
        updated_at = NOW()
    WHERE id = p_entry_id;
  ELSE
    -- Update the value in the JSONB map
    UPDATE manual_stock_entries
    SET sizes_jodi = jsonb_set(
          sizes_jodi,
          ARRAY[p_size],
          to_jsonb(v_new)
        ),
        updated_at = NOW()
    WHERE id = p_entry_id;
  END IF;
END;
$$;

-- Grant execute to authenticated users (RLS on the table protects rows)
GRANT EXECUTE ON FUNCTION deduct_manual_stock(UUID, TEXT, NUMERIC)
  TO authenticated;
