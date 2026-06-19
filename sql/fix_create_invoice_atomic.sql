-- ==============================================================================
-- FIX: Invoice Creation missing columns
-- This recreates the create_invoice_atomic function to correctly map 
-- gst_amount, total_amount, and hsn_code during invoice_item insertion.
--
-- Run this in the Supabase SQL Editor
-- ==============================================================================

CREATE OR REPLACE FUNCTION create_invoice_atomic(
  p_invoice_data JSONB,
  p_items        JSONB  -- JSON array of item objects
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_invoice_number TEXT;
  v_invoice_id     UUID;
  v_invoice_row    JSONB;
  v_item           JSONB;
  v_item_id        UUID;
BEGIN
  -- Verify caller is authenticated
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Not authenticated.';
  END IF;

  -- Step 1: Generate invoice number atomically
  SELECT generate_invoice_number() INTO v_invoice_number;

  -- Step 2: Insert the invoice
  INSERT INTO invoices (
    customer_id,
    invoice_number,
    date,
    subtotal,
    cgst_amount,
    sgst_amount,
    igst_amount,
    total,
    is_intrastate,
    notes,
    status,
    payment_status,
    created_by,
    created_at,
    updated_at
  )
  VALUES (
    (p_invoice_data->>'customer_id')::UUID,
    v_invoice_number,
    (p_invoice_data->>'date')::DATE,
    (p_invoice_data->>'subtotal')::NUMERIC,
    COALESCE((p_invoice_data->>'cgst_amount')::NUMERIC, 0),
    COALESCE((p_invoice_data->>'sgst_amount')::NUMERIC, 0),
    COALESCE((p_invoice_data->>'igst_amount')::NUMERIC, 0),
    (p_invoice_data->>'total')::NUMERIC,
    COALESCE((p_invoice_data->>'is_intrastate')::BOOLEAN, true),
    p_invoice_data->>'notes',
    COALESCE(p_invoice_data->>'status', 'active'),
    'pending',
    auth.uid(),
    NOW(),
    NOW()
  )
  RETURNING id INTO v_invoice_id;

  -- Step 3: Insert all items
  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    INSERT INTO invoice_items (
      id,
      invoice_id,
      description,
      design_id,
      quantity,
      unit,
      size,
      rate,
      taxable_amount,
      gst_rate,
      gst_amount,
      total_amount,
      hsn_code,
      sort_order
    ) VALUES (
      gen_random_uuid(),
      v_invoice_id,
      v_item->>'description',
      NULLIF(v_item->>'design_id', '')::UUID,
      (v_item->>'quantity')::NUMERIC,
      COALESCE(v_item->>'unit', 'Pairs'),
      v_item->>'size',
      (v_item->>'rate')::NUMERIC,
      (v_item->>'taxable_amount')::NUMERIC,
      COALESCE((v_item->>'gst_rate')::NUMERIC, 3.0),
      (v_item->>'gst_amount')::NUMERIC,
      COALESCE((v_item->>'total_amount')::NUMERIC, (v_item->>'total')::NUMERIC),
      COALESCE(v_item->>'hsn_code', '7117'),
      COALESCE((v_item->>'sort_order')::INTEGER, 0)
    );
  END LOOP;

  -- Return the full invoice row as JSON
  SELECT to_jsonb(i) INTO v_invoice_row
  FROM invoices i
  WHERE i.id = v_invoice_id;

  RETURN v_invoice_row;
END;
$$;
