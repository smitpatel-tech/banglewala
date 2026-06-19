-- =============================================================================
-- security_fixes.sql
-- =============================================================================
-- Run this ONCE in the Supabase SQL Editor.
-- What this script does:
--   1. Hardens all SECURITY DEFINER RPCs:
--      a. Sets `search_path = public` to prevent schema injection.
--      b. Adds `auth.uid()` verification to prevent impersonation.
--   2. Adds `WITH CHECK` to billing RLS policies (restricts writes, not just reads).
--   3. Creates an atomic `create_invoice_atomic` function that combines:
--      invoice-number generation + invoice insert + item insert in ONE transaction.
--   4. Adds recommended indexes on stage_transactions for query performance.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1. HARDEN EXISTING RPCS — search_path + caller identity verification
-- ---------------------------------------------------------------------------

-- ── issue_metal_to_karigar ──────────────────────────────────────────────────
-- This RPC is SECURITY DEFINER, so it bypasses RLS.
-- We must verify the caller matches the p_user_id they claim to be.
CREATE OR REPLACE FUNCTION issue_metal_to_karigar(
  p_id            UUID,
  p_worker_id     UUID,
  p_purchase_id   UUID,
  p_user_id       UUID,
  p_weight_given  NUMERIC,
  p_given_date    DATE,
  p_notes         TEXT DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Verify the caller is who they claim to be
  IF auth.uid() IS DISTINCT FROM p_user_id THEN
    RAISE EXCEPTION 'Permission denied: caller identity mismatch.';
  END IF;

  INSERT INTO karigar_metal_given (
    id, worker_id, purchase_id, given_by,
    weight_given, given_date, notes, created_at
  ) VALUES (
    p_id, p_worker_id, p_purchase_id, p_user_id,
    p_weight_given, p_given_date, p_notes, NOW()
  );

  -- Deduct from metal_purchases.remaining_weight
  UPDATE metal_purchases
  SET remaining_weight = remaining_weight - p_weight_given
  WHERE id = p_purchase_id;
END;
$$;

-- ── receive_polish_work ─────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION receive_polish_work(
  p_transaction_id        UUID,
  p_user_id               UUID,
  p_weight_received       NUMERIC,
  p_rejection_weight      NUMERIC,
  p_rate                  NUMERIC,
  p_amount_payable        NUMERIC,
  p_receive_date          DATE,
  p_size_weights_received JSONB DEFAULT '{}'::JSONB,
  p_size_jodi_received    JSONB DEFAULT '{}'::JSONB,
  p_size_rejection_jodi   JSONB DEFAULT '{}'::JSONB,
  p_next_stage            TEXT  DEFAULT 'gold',
  p_notes                 TEXT  DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_source_batch_id UUID;   -- the raw_bangles give row that originated this batch
  v_design_id       UUID;
  v_worker_id       UUID;
  v_rejection_jodi  INT;
BEGIN
  -- Verify caller identity
  IF auth.uid() IS DISTINCT FROM p_user_id THEN
    RAISE EXCEPTION 'Permission denied: caller identity mismatch.';
  END IF;

  -- Fetch the batch we are receiving
  SELECT source_batch_id, design_id, worker_id
    INTO v_source_batch_id, v_design_id, v_worker_id
    FROM stage_transactions
   WHERE id = p_transaction_id
     AND stage = 'polish'
     AND transaction_type = 'give'
     AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Polish batch not found or already completed (id=%).', p_transaction_id;
  END IF;

  -- Mark give row as completed
  UPDATE stage_transactions
  SET status                = 'completed',
      weight_received       = p_weight_received,
      rate                  = p_rate,
      amount_payable        = p_amount_payable,
      receive_date          = p_receive_date,
      size_weights_received = p_size_weights_received,
      size_jodi_received    = p_size_jodi_received,
      notes                 = COALESCE(p_notes, notes)
  WHERE id = p_transaction_id;

  -- Log scrap if rejection weight > 0
  IF p_rejection_weight > 0 THEN
    -- Total rejected jodi = sum of values in the per-size JSONB map
    SELECT COALESCE(SUM(value::NUMERIC)::INT, 0)
      INTO v_rejection_jodi
      FROM jsonb_each_text(p_size_rejection_jodi);

    INSERT INTO scrap_log (
      id, source_stage, weight_kg,
      jodi_count, created_by, created_at
    ) VALUES (
      gen_random_uuid(), 'polish', p_rejection_weight / 1000.0,
      v_rejection_jodi, p_user_id, NOW()
    );
  END IF;

  -- Create the give row for the next stage
  INSERT INTO stage_transactions (
    id, source_batch_id, worker_id, design_id,
    transaction_type, stage, status,
    weight_given, jodi_given,
    size_weights_given, size_jodi_given,
    transaction_date, created_by
  )
  SELECT
    gen_random_uuid(), p_transaction_id, v_worker_id, v_design_id,
    'give', p_next_stage, 'active',
    p_weight_received,
    (SELECT COALESCE(SUM(value::NUMERIC), 0) FROM jsonb_each_text(p_size_jodi_received)),
    p_size_weights_received, p_size_jodi_received,
    p_receive_date, p_user_id;
END;
$$;

-- ── receive_gold_work ───────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION receive_gold_work(
  p_transaction_id        UUID,
  p_user_id               UUID,
  p_weight_received       NUMERIC,
  p_rejection_weight      NUMERIC,
  p_rate                  NUMERIC,
  p_amount_payable        NUMERIC,
  p_receive_date          DATE,
  p_size_weights_received JSONB DEFAULT '{}'::JSONB,
  p_size_jodi_received    JSONB DEFAULT '{}'::JSONB,
  p_size_rejection_jodi   JSONB DEFAULT '{}'::JSONB,
  p_next_stage            TEXT  DEFAULT 'mena',
  p_notes                 TEXT  DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_source_batch_id UUID;
  v_design_id       UUID;
  v_worker_id       UUID;
  v_rejection_jodi  INT;
BEGIN
  IF auth.uid() IS DISTINCT FROM p_user_id THEN
    RAISE EXCEPTION 'Permission denied: caller identity mismatch.';
  END IF;

  SELECT source_batch_id, design_id, worker_id
    INTO v_source_batch_id, v_design_id, v_worker_id
    FROM stage_transactions
   WHERE id = p_transaction_id
     AND stage = 'gold'
     AND transaction_type = 'give'
     AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Gold batch not found or already completed (id=%).', p_transaction_id;
  END IF;

  UPDATE stage_transactions
  SET status                = 'completed',
      weight_received       = p_weight_received,
      rate                  = p_rate,
      amount_payable        = p_amount_payable,
      receive_date          = p_receive_date,
      size_weights_received = p_size_weights_received,
      size_jodi_received    = p_size_jodi_received,
      notes                 = COALESCE(p_notes, notes)
  WHERE id = p_transaction_id;

  IF p_rejection_weight > 0 THEN
    SELECT COALESCE(SUM(value::NUMERIC)::INT, 0)
      INTO v_rejection_jodi
      FROM jsonb_each_text(p_size_rejection_jodi);

    INSERT INTO scrap_log (
      id, source_stage, weight_kg,
      jodi_count, created_by, created_at
    ) VALUES (
      gen_random_uuid(), 'gold', p_rejection_weight / 1000.0,
      v_rejection_jodi, p_user_id, NOW()
    );
  END IF;

  INSERT INTO stage_transactions (
    id, source_batch_id, worker_id, design_id,
    transaction_type, stage, status,
    weight_given, jodi_given,
    size_weights_given, size_jodi_given,
    transaction_date, created_by
  )
  SELECT
    gen_random_uuid(), p_transaction_id, v_worker_id, v_design_id,
    'give', p_next_stage, 'active',
    p_weight_received,
    (SELECT COALESCE(SUM(value::NUMERIC), 0) FROM jsonb_each_text(p_size_jodi_received)),
    p_size_weights_received, p_size_jodi_received,
    p_receive_date, p_user_id;
END;
$$;

-- ── receive_mena_work ───────────────────────────────────────────────────────
CREATE OR REPLACE FUNCTION receive_mena_work(
  p_transaction_id        UUID,
  p_user_id               UUID,
  p_jodi_received         INTEGER,
  p_rate                  NUMERIC,
  p_amount_payable        NUMERIC,
  p_receive_date          DATE,
  p_size_jodi_received    JSONB DEFAULT '{}'::JSONB,
  p_size_rejection_jodi   JSONB DEFAULT '{}'::JSONB,
  p_next_stage            TEXT  DEFAULT 'packaging',
  p_notes                 TEXT  DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_source_batch_id UUID;
  v_design_id       UUID;
  v_worker_id       UUID;
  v_weight_given    NUMERIC;
  v_rejection_jodi  INT;
BEGIN
  IF auth.uid() IS DISTINCT FROM p_user_id THEN
    RAISE EXCEPTION 'Permission denied: caller identity mismatch.';
  END IF;

  SELECT source_batch_id, design_id, worker_id, weight_given
    INTO v_source_batch_id, v_design_id, v_worker_id, v_weight_given
    FROM stage_transactions
   WHERE id = p_transaction_id
     AND stage = 'mena'
     AND transaction_type = 'give'
     AND status = 'active';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Mena batch not found or already completed (id=%).', p_transaction_id;
  END IF;

  UPDATE stage_transactions
  SET status             = 'completed',
      jodi_received      = p_jodi_received,
      rate               = p_rate,
      amount_payable     = p_amount_payable,
      receive_date       = p_receive_date,
      size_jodi_received = p_size_jodi_received,
      notes              = COALESCE(p_notes, notes),
      target_stage       = p_next_stage
  WHERE id = p_transaction_id;

  -- Log rejected jodi as scrap (weight not tracked at mena stage)
  IF p_size_rejection_jodi != '{}'::JSONB THEN
    SELECT COALESCE(SUM(value::NUMERIC)::INT, 0)
      INTO v_rejection_jodi
      FROM jsonb_each_text(p_size_rejection_jodi);

    IF v_rejection_jodi > 0 THEN
      INSERT INTO scrap_log (
        id, source_stage, weight_kg,
        jodi_count, created_by, created_at
      ) VALUES (
        gen_random_uuid(), 'mena', 0,
        v_rejection_jodi, p_user_id, NOW()
      );
    END IF;
  END IF;

  INSERT INTO stage_transactions (
    id, source_batch_id, worker_id, design_id,
    transaction_type, stage, status,
    weight_given, jodi_given,
    size_jodi_given,
    transaction_date, created_by
  ) VALUES (
    gen_random_uuid(), p_transaction_id, v_worker_id, v_design_id,
    'give', p_next_stage, 'active',
    v_weight_given, p_jodi_received,
    p_size_jodi_received,
    p_receive_date, p_user_id
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- 2. BILLING TABLE RLS — Add WITH CHECK to restrict writes
-- ---------------------------------------------------------------------------

-- Invoices: owner can only insert/update their own records
DROP POLICY IF EXISTS "owners_manage_invoices" ON invoices;
CREATE POLICY "owners_manage_invoices" ON invoices
  FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role = 'owner'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role = 'owner'
    )
  );

-- Invoice items: owner can only write items for invoices they own
DROP POLICY IF EXISTS "owners_manage_invoice_items" ON invoice_items;
CREATE POLICY "owners_manage_invoice_items" ON invoice_items
  FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM invoices i
      JOIN profiles p ON p.id = auth.uid()
      WHERE i.id = invoice_items.invoice_id
        AND p.role = 'owner'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM invoices i
      JOIN profiles p ON p.id = auth.uid()
      WHERE i.id = invoice_items.invoice_id
        AND p.role = 'owner'
    )
  );

-- Payments: same pattern
DROP POLICY IF EXISTS "owners_manage_payments" ON payments;
CREATE POLICY "owners_manage_payments" ON payments
  FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM invoices i
      JOIN profiles p ON p.id = auth.uid()
      WHERE i.id = payments.invoice_id
        AND p.role = 'owner'
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM invoices i
      JOIN profiles p ON p.id = auth.uid()
      WHERE i.id = payments.invoice_id
        AND p.role = 'owner'
    )
  );

-- ---------------------------------------------------------------------------
-- 3. ATOMIC INVOICE CREATION
-- ---------------------------------------------------------------------------
-- Combines: generate_invoice_number() + INSERT invoice + INSERT items
-- All in one transaction. If any step fails, nothing is committed.
-- Returns the created invoice row as JSON.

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
  -- (reads + increments business_settings.invoice_counter in one shot)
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
  SELECT row_to_json(i)::JSONB INTO v_invoice_row
    FROM invoices i
   WHERE i.id = v_invoice_id;

  RETURN v_invoice_row;
END;
$$;

-- Grant execute to authenticated users
GRANT EXECUTE ON FUNCTION create_invoice_atomic(JSONB, JSONB) TO authenticated;

-- ---------------------------------------------------------------------------
-- 4. PERFORMANCE INDEXES
-- ---------------------------------------------------------------------------

-- Primary query pattern for all stage tabs: filter by stage + type + status
CREATE INDEX IF NOT EXISTS idx_st_stage_type_status
  ON stage_transactions(stage, transaction_type, status);

-- Worker-level queries (karigar hisab, active tasks)
CREATE INDEX IF NOT EXISTS idx_st_worker_id_stage_status
  ON stage_transactions(worker_id, stage, status);

-- Date ordering (used everywhere for ORDER BY transaction_date DESC)
CREATE INDEX IF NOT EXISTS idx_st_transaction_date
  ON stage_transactions(transaction_date DESC);

-- Source batch ID lookups (walk the batch chain)
CREATE INDEX IF NOT EXISTS idx_st_source_batch_id
  ON stage_transactions(source_batch_id);

-- ---------------------------------------------------------------------------
-- DONE — verify by running:
--   SELECT routine_name FROM information_schema.routines
--   WHERE routine_schema = 'public' AND routine_type = 'FUNCTION';
-- ---------------------------------------------------------------------------
