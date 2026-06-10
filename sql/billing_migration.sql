-- ============================================================
-- BILLING MODULE MIGRATION
-- Run this in the Supabase SQL Editor
-- Creates: customers, invoices, invoice_items, payments tables
-- RLS policies, views, trigger, and helper function
-- ============================================================

-- ────────────────────────────────────────────────────────────
-- STEP 1: Add billing columns to business_settings
-- ────────────────────────────────────────────────────────────

ALTER TABLE business_settings
  ADD COLUMN IF NOT EXISTS current_invoice_number INT DEFAULT 0,
  ADD COLUMN IF NOT EXISTS gstin              TEXT,
  ADD COLUMN IF NOT EXISTS bank_name          TEXT,
  ADD COLUMN IF NOT EXISTS account_number     TEXT,
  ADD COLUMN IF NOT EXISTS ifsc_code          TEXT,
  ADD COLUMN IF NOT EXISTS address            TEXT,
  ADD COLUMN IF NOT EXISTS city               TEXT,
  ADD COLUMN IF NOT EXISTS state              TEXT,
  ADD COLUMN IF NOT EXISTS pincode            TEXT;

-- ────────────────────────────────────────────────────────────
-- STEP 2: Create customers table
-- ────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS customers (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  business_name     TEXT NOT NULL,
  contact_person    TEXT,
  phone             TEXT,
  email             TEXT,
  is_gst_registered BOOLEAN DEFAULT false,
  gstin             TEXT,
  state             TEXT DEFAULT 'Gujarat',
  state_code        TEXT DEFAULT '24',
  address_line1     TEXT,
  address_line2     TEXT,
  city              TEXT,
  pincode           TEXT,
  notes             TEXT,
  created_by        UUID REFERENCES profiles(id),
  created_at        TIMESTAMPTZ DEFAULT NOW(),
  updated_at        TIMESTAMPTZ DEFAULT NOW()
);

-- ────────────────────────────────────────────────────────────
-- STEP 3: Create invoices table
-- ────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS invoices (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_number   TEXT UNIQUE NOT NULL,
  customer_id      UUID REFERENCES customers(id),
  date             DATE NOT NULL DEFAULT CURRENT_DATE,
  subtotal         NUMERIC(12,2) NOT NULL DEFAULT 0,
  cgst_amount      NUMERIC(12,2) NOT NULL DEFAULT 0,
  sgst_amount      NUMERIC(12,2) NOT NULL DEFAULT 0,
  igst_amount      NUMERIC(12,2) NOT NULL DEFAULT 0,
  total            NUMERIC(12,2) NOT NULL DEFAULT 0,
  amount_paid      NUMERIC(12,2) NOT NULL DEFAULT 0,
  payment_status   TEXT NOT NULL DEFAULT 'pending'
                   CHECK (payment_status IN ('pending', 'partial', 'paid')),
  is_interstate    BOOLEAN NOT NULL DEFAULT false,
  notes            TEXT,
  status           TEXT NOT NULL DEFAULT 'active'
                   CHECK (status IN ('active', 'draft', 'cancelled')),
  created_by       UUID REFERENCES profiles(id),
  created_at       TIMESTAMPTZ DEFAULT NOW(),
  updated_at       TIMESTAMPTZ DEFAULT NOW()
);

-- Computed balance_due column (total - amount_paid)
ALTER TABLE invoices
  ADD COLUMN IF NOT EXISTS balance_due NUMERIC(12,2)
  GENERATED ALWAYS AS (total - amount_paid) STORED;

-- ────────────────────────────────────────────────────────────
-- STEP 4: Create invoice_items table
-- ────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS invoice_items (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id      UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  design_id       UUID REFERENCES designs(id),
  description     TEXT NOT NULL,
  hsn_code        TEXT DEFAULT '7117',
  size            TEXT,
  unit            TEXT DEFAULT 'Pairs',
  quantity        NUMERIC(10,3) NOT NULL,
  rate            NUMERIC(10,2) NOT NULL,
  taxable_amount  NUMERIC(12,2) NOT NULL,
  gst_rate        NUMERIC(5,2) NOT NULL DEFAULT 3.0,
  gst_amount      NUMERIC(12,2) NOT NULL,
  total           NUMERIC(12,2) NOT NULL,
  sort_order      INT DEFAULT 0
);

-- ────────────────────────────────────────────────────────────
-- STEP 5: Create payments table
-- ────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS payments (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id    UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  amount        NUMERIC(12,2) NOT NULL CHECK (amount > 0),
  date          DATE NOT NULL DEFAULT CURRENT_DATE,
  payment_mode  TEXT NOT NULL
                CHECK (payment_mode IN ('cash', 'upi', 'bank', 'cheque', 'other')),
  reference     TEXT,
  notes         TEXT,
  created_by    UUID REFERENCES profiles(id),
  created_at    TIMESTAMPTZ DEFAULT NOW()
);

-- ────────────────────────────────────────────────────────────
-- STEP 6: RLS Policies — Owner only for all billing tables
-- ────────────────────────────────────────────────────────────

ALTER TABLE customers     ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices      ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoice_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments      ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if any, then recreate
DROP POLICY IF EXISTS "owner_all_customers"     ON customers;
DROP POLICY IF EXISTS "owner_all_invoices"      ON invoices;
DROP POLICY IF EXISTS "owner_all_invoice_items" ON invoice_items;
DROP POLICY IF EXISTS "owner_all_payments"      ON payments;

CREATE POLICY "owner_all_customers" ON customers FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role = 'owner'
    )
  );

CREATE POLICY "owner_all_invoices" ON invoices FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM profiles
      WHERE profiles.id = auth.uid()
        AND profiles.role = 'owner'
    )
  );

CREATE POLICY "owner_all_invoice_items" ON invoice_items FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM invoices i
      JOIN profiles p ON p.id = auth.uid()
      WHERE i.id = invoice_items.invoice_id
        AND p.role = 'owner'
    )
  );

CREATE POLICY "owner_all_payments" ON payments FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM invoices i
      JOIN profiles p ON p.id = auth.uid()
      WHERE i.id = payments.invoice_id
        AND p.role = 'owner'
    )
  );

-- ────────────────────────────────────────────────────────────
-- STEP 7: Atomic invoice number generator
-- Called at save time only — no gaps from cancelled forms
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION generate_invoice_number()
RETURNS TEXT
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_num INT;
  v_settings_id UUID;
BEGIN
  SELECT id INTO v_settings_id
  FROM business_settings
  LIMIT 1;

  IF v_settings_id IS NULL THEN
    RAISE EXCEPTION 'Business settings not configured';
  END IF;

  UPDATE business_settings
  SET current_invoice_number = current_invoice_number + 1
  WHERE id = v_settings_id
  RETURNING current_invoice_number INTO v_num;

  RETURN 'INV-' || LPAD(v_num::TEXT, 4, '0');
END;
$$;

-- ────────────────────────────────────────────────────────────
-- STEP 8: Trigger to auto-update invoice payment status
-- Fires after any INSERT/UPDATE/DELETE on payments
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE FUNCTION sync_invoice_payment_status()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
  v_invoice_id UUID;
  v_total      NUMERIC(12,2);
  v_paid       NUMERIC(12,2);
  v_status     TEXT;
BEGIN
  v_invoice_id := COALESCE(NEW.invoice_id, OLD.invoice_id);

  SELECT total, COALESCE(SUM(p.amount), 0)
  INTO v_total, v_paid
  FROM invoices
  LEFT JOIN payments p ON p.invoice_id = invoices.id
  WHERE invoices.id = v_invoice_id
  GROUP BY total;

  v_status := CASE
    WHEN v_paid <= 0             THEN 'pending'
    WHEN v_paid >= v_total       THEN 'paid'
    ELSE                              'partial'
  END;

  UPDATE invoices
  SET
    amount_paid    = v_paid,
    payment_status = v_status,
    updated_at     = NOW()
  WHERE id = v_invoice_id;

  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_invoice_payment_status ON payments;
CREATE TRIGGER trg_sync_invoice_payment_status
AFTER INSERT OR UPDATE OR DELETE ON payments
FOR EACH ROW EXECUTE FUNCTION sync_invoice_payment_status();

-- ────────────────────────────────────────────────────────────
-- STEP 9: Dashboard stats view
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE VIEW invoice_dashboard_stats AS
SELECT
  COALESCE((
    SELECT SUM(balance_due)
    FROM invoices
    WHERE payment_status IN ('pending', 'partial')
      AND status = 'active'
  ), 0)::NUMERIC(12,2)                                       AS total_outstanding,

  (
    SELECT COUNT(*)
    FROM invoices
    WHERE payment_status IN ('pending', 'partial')
      AND status = 'active'
  )::INT                                                     AS pending_invoice_count,

  COALESCE((
    SELECT SUM(amount)
    FROM payments
    WHERE DATE_TRUNC('month', date) = DATE_TRUNC('month', CURRENT_DATE)
  ), 0)::NUMERIC(12,2)                                       AS received_this_month,

  (
    SELECT COUNT(DISTINCT invoice_id)
    FROM payments
    WHERE DATE_TRUNC('month', date) = DATE_TRUNC('month', CURRENT_DATE)
  )::INT                                                     AS paid_invoices_this_month,

  COALESCE((
    SELECT SUM(total)
    FROM invoices
    WHERE status = 'active'
  ), 0)::NUMERIC(12,2)                                       AS total_invoiced_all_time,

  (
    SELECT COUNT(*)
    FROM invoices
    WHERE status = 'active'
  )::INT                                                     AS total_invoice_count,

  COALESCE((
    SELECT AVG(EXTRACT(DAY FROM p.date - i.date))
    FROM invoices i
    JOIN payments p ON p.invoice_id = i.id
    WHERE i.payment_status = 'paid'
  ), 0)::NUMERIC(6,1)                                        AS avg_days_to_payment;

-- ────────────────────────────────────────────────────────────
-- STEP 10: Outstanding invoices view
-- ────────────────────────────────────────────────────────────

CREATE OR REPLACE VIEW invoices_outstanding AS
SELECT
  i.id,
  i.invoice_number,
  i.customer_id,
  c.business_name,
  c.gstin          AS customer_gstin,
  c.state          AS customer_state,
  i.date,
  i.subtotal,
  i.cgst_amount,
  i.sgst_amount,
  i.igst_amount,
  i.total,
  i.amount_paid,
  i.balance_due,
  i.payment_status,
  i.is_interstate,
  i.notes,
  i.created_at,
  EXTRACT(DAY FROM CURRENT_DATE - i.date)::INT AS days_outstanding
FROM invoices i
JOIN customers c ON i.customer_id = c.id
WHERE i.payment_status IN ('pending', 'partial')
  AND i.status = 'active'
ORDER BY i.date ASC;

-- ────────────────────────────────────────────────────────────
-- DONE — Run this once in Supabase SQL Editor
-- ────────────────────────────────────────────────────────────
