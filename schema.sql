-- 1. Profiles
CREATE TABLE IF NOT EXISTS profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id),
  full_name TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('owner', 'manager')),
  language_pref TEXT DEFAULT 'en' CHECK (language_pref IN ('en', 'gu')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 2. Metal Purchases
CREATE TABLE IF NOT EXISTS metal_purchases (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  date DATE NOT NULL,
  supplier_name TEXT NOT NULL,
  metal_type TEXT NOT NULL,
  weight_kg NUMERIC(10,3) NOT NULL,
  rate_per_kg NUMERIC(10,2) NOT NULL,
  total_cost NUMERIC(12,2) GENERATED ALWAYS AS (weight_kg * rate_per_kg) STORED,
  bill_number TEXT,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Workers
CREATE TABLE IF NOT EXISTS workers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  contact TEXT,
  address TEXT,
  worker_type TEXT NOT NULL CHECK (worker_type IN ('raw_bangles', 'polish', 'gold', 'mena')),
  rate NUMERIC(10,2) NOT NULL,
  is_active BOOLEAN DEFAULT TRUE,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. Karigar Metal Given
CREATE TABLE IF NOT EXISTS karigar_metal_given (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  worker_id UUID NOT NULL REFERENCES workers(id),
  date DATE NOT NULL,
  weight_kg NUMERIC(10,3) NOT NULL,
  purchase_ref_id UUID REFERENCES metal_purchases(id),
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. Designs
CREATE TABLE IF NOT EXISTS designs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  design_number TEXT NOT NULL UNIQUE,
  name_en TEXT NOT NULL,
  name_gu TEXT,
  photo_url TEXT,
  category TEXT,
  hsn_code TEXT DEFAULT '7117',
  notes TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 6. Stage Transactions
CREATE TABLE IF NOT EXISTS stage_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  worker_id UUID NOT NULL REFERENCES workers(id),
  stage TEXT NOT NULL CHECK (stage IN ('raw_bangles', 'polish', 'gold', 'mena')),
  design_id UUID REFERENCES designs(id),
  date_given DATE NOT NULL,
  weight_given_kg NUMERIC(10,3),
  jodi_given INTEGER,
  date_received DATE,
  weight_received_kg NUMERIC(10,3),
  jodi_received INTEGER,
  rejection_weight_kg NUMERIC(10,3) DEFAULT 0,
  rejection_jodi INTEGER DEFAULT 0,
  scrap_weight_kg NUMERIC(10,3) DEFAULT 0,
  scrap_jodi INTEGER DEFAULT 0,
  rate NUMERIC(10,2) NOT NULL,
  amount NUMERIC(12,2),
  month_year TEXT NOT NULL,
  notes TEXT,
  is_received BOOLEAN DEFAULT FALSE,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 7. Monthly Settlements
CREATE TABLE IF NOT EXISTS monthly_settlements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  worker_id UUID NOT NULL REFERENCES workers(id),
  stage TEXT NOT NULL CHECK (stage IN ('raw_bangles', 'polish', 'gold', 'mena')),
  month_year TEXT NOT NULL,
  total_weight_kg NUMERIC(10,3),
  total_jodi INTEGER,
  total_earned NUMERIC(12,2),
  advance_paid NUMERIC(12,2) DEFAULT 0,
  balance_paid NUMERIC(12,2) DEFAULT 0,
  payment_date DATE,
  payment_mode TEXT CHECK (payment_mode IN ('cash', 'upi', 'bank_transfer', 'cheque')),
  payment_reference TEXT,
  is_settled BOOLEAN DEFAULT FALSE,
  notes TEXT,
  settled_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (worker_id, month_year)
);

-- 8. Inventory Stock
CREATE TABLE IF NOT EXISTS inventory_stock (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  design_id UUID NOT NULL REFERENCES designs(id) UNIQUE,
  jodi_2_2 INTEGER DEFAULT 0,
  jodi_2_4 INTEGER DEFAULT 0,
  jodi_2_6 INTEGER DEFAULT 0,
  jodi_2_8 INTEGER DEFAULT 0,
  loose_bags INTEGER DEFAULT 0,
  last_updated TIMESTAMPTZ DEFAULT NOW()
);

-- 9. Box Types
CREATE TABLE IF NOT EXISTS box_types (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  jodi_count INTEGER NOT NULL,
  size_breakdown JSONB NOT NULL,
  notes TEXT,
  is_active BOOLEAN DEFAULT TRUE,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 10. Box Stock
CREATE TABLE IF NOT EXISTS box_stock (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  design_id UUID NOT NULL REFERENCES designs(id),
  box_type_id UUID NOT NULL REFERENCES box_types(id),
  quantity INTEGER DEFAULT 0,
  last_updated TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (design_id, box_type_id)
);

-- 11. Packaging Records
CREATE TABLE IF NOT EXISTS packaging_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  date DATE NOT NULL,
  design_id UUID NOT NULL REFERENCES designs(id),
  pack_type TEXT NOT NULL CHECK (pack_type IN ('loose', 'box')),
  box_type_id UUID REFERENCES box_types(id),
  quantity INTEGER NOT NULL,
  size_breakdown JSONB,
  total_jodi INTEGER,
  rejection_jodi INTEGER DEFAULT 0,
  scrap_jodi INTEGER DEFAULT 0,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 12. Scrap Log
CREATE TABLE IF NOT EXISTS scrap_log (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  date DATE NOT NULL,
  source_stage TEXT NOT NULL CHECK (source_stage IN ('gold', 'mena', 'final_check')),
  design_id UUID REFERENCES designs(id),
  weight_kg NUMERIC(10,3) DEFAULT 0,
  jodi_count INTEGER DEFAULT 0,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 13. Customers
CREATE TABLE IF NOT EXISTS customers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  business_name TEXT NOT NULL,
  contact_person TEXT,
  gstin TEXT,
  address TEXT,
  city TEXT,
  state TEXT DEFAULT 'Gujarat',
  state_code TEXT DEFAULT '24',
  pincode TEXT,
  phone TEXT,
  email TEXT,
  is_registered_gst BOOLEAN DEFAULT TRUE,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 14. Invoices
CREATE TABLE IF NOT EXISTS invoices (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_number TEXT NOT NULL UNIQUE,
  date DATE NOT NULL,
  customer_id UUID NOT NULL REFERENCES customers(id),
  subtotal NUMERIC(12,2) NOT NULL,
  cgst_amount NUMERIC(12,2) DEFAULT 0,
  sgst_amount NUMERIC(12,2) DEFAULT 0,
  igst_amount NUMERIC(12,2) DEFAULT 0,
  total NUMERIC(12,2) NOT NULL,
  payment_status TEXT DEFAULT 'pending' CHECK (payment_status IN ('pending', 'partial', 'paid')),
  amount_paid NUMERIC(12,2) DEFAULT 0,
  balance_due NUMERIC(12,2),
  notes TEXT,
  is_intrastate BOOLEAN DEFAULT TRUE,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 15. Invoice Items
CREATE TABLE IF NOT EXISTS invoice_items (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id UUID NOT NULL REFERENCES invoices(id) ON DELETE CASCADE,
  design_id UUID REFERENCES designs(id),
  description TEXT NOT NULL,
  hsn_code TEXT NOT NULL DEFAULT '7117',
  quantity NUMERIC(10,3) NOT NULL,
  unit TEXT NOT NULL,
  rate NUMERIC(10,2) NOT NULL,
  gst_rate NUMERIC(5,2) DEFAULT 3.0,
  taxable_amount NUMERIC(12,2) NOT NULL,
  gst_amount NUMERIC(12,2) NOT NULL,
  total_amount NUMERIC(12,2) NOT NULL,
  sort_order INTEGER DEFAULT 0
);

-- 16. Payments
CREATE TABLE IF NOT EXISTS payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  invoice_id UUID NOT NULL REFERENCES invoices(id),
  date DATE NOT NULL,
  amount NUMERIC(12,2) NOT NULL,
  mode TEXT NOT NULL CHECK (mode IN ('cash', 'upi', 'bank_transfer', 'cheque')),
  reference TEXT,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 17. Business Settings
CREATE TABLE IF NOT EXISTS business_settings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  business_name TEXT NOT NULL,
  gstin TEXT NOT NULL,
  address TEXT NOT NULL,
  city TEXT DEFAULT 'Rajkot',
  state TEXT DEFAULT 'Gujarat',
  state_code TEXT DEFAULT '24',
  pincode TEXT,
  phone TEXT,
  email TEXT,
  bank_name TEXT,
  account_number TEXT,
  ifsc_code TEXT,
  logo_url TEXT,
  invoice_prefix TEXT DEFAULT 'INV',
  invoice_start_number INTEGER DEFAULT 1,
  current_invoice_number INTEGER DEFAULT 1,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Helper function for RLS
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS TEXT AS $$
  SELECT role FROM profiles WHERE id = auth.uid();
$$ LANGUAGE sql SECURITY DEFINER;

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE metal_purchases ENABLE ROW LEVEL SECURITY;
ALTER TABLE workers ENABLE ROW LEVEL SECURITY;
ALTER TABLE karigar_metal_given ENABLE ROW LEVEL SECURITY;
ALTER TABLE designs ENABLE ROW LEVEL SECURITY;
ALTER TABLE stage_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE monthly_settlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE inventory_stock ENABLE ROW LEVEL SECURITY;
ALTER TABLE box_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE box_stock ENABLE ROW LEVEL SECURITY;
ALTER TABLE packaging_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE scrap_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;
ALTER TABLE invoice_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE business_settings ENABLE ROW LEVEL SECURITY;

-- Setup RLS Policies

-- 1. Profiles
CREATE POLICY "Users can read all profiles" ON profiles FOR SELECT TO authenticated USING (true);
CREATE POLICY "Users can insert their own profile" ON profiles FOR INSERT TO authenticated WITH CHECK (id = auth.uid());
CREATE POLICY "Users can update their own profile" ON profiles FOR UPDATE TO authenticated USING (id = auth.uid());

-- 2. Stage Transactions, Karigar Metal Given, Packaging Records
CREATE POLICY "Enable read for all authenticated users" ON stage_transactions FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON stage_transactions FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for all authenticated users" ON stage_transactions FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner only" ON stage_transactions FOR DELETE TO authenticated USING (get_user_role() = 'owner');

CREATE POLICY "Enable read for all authenticated users" ON karigar_metal_given FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON karigar_metal_given FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for all authenticated users" ON karigar_metal_given FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner only" ON karigar_metal_given FOR DELETE TO authenticated USING (get_user_role() = 'owner');

CREATE POLICY "Enable read for all authenticated users" ON packaging_records FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON packaging_records FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for all authenticated users" ON packaging_records FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner only" ON packaging_records FOR DELETE TO authenticated USING (get_user_role() = 'owner');

-- 3. Workers
CREATE POLICY "Enable read for all authenticated users" ON workers FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON workers FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for all authenticated users" ON workers FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner only" ON workers FOR DELETE TO authenticated USING (get_user_role() = 'owner');

-- Prevent manager from deactivating worker via trigger
CREATE OR REPLACE FUNCTION check_worker_update()
RETURNS TRIGGER AS $$
BEGIN
  IF get_user_role() = 'manager' THEN
    IF NEW.is_active = FALSE AND OLD.is_active = TRUE THEN
      RAISE EXCEPTION 'Managers cannot deactivate workers';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_worker_update_trigger
BEFORE UPDATE ON workers
FOR EACH ROW
EXECUTE FUNCTION check_worker_update();

-- 4. Designs, Inventory Stock, Box Stock
CREATE POLICY "Enable read access" ON designs FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert" ON designs FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update" ON designs FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner" ON designs FOR DELETE TO authenticated USING (get_user_role() = 'owner');

CREATE POLICY "Enable read access" ON inventory_stock FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert" ON inventory_stock FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update" ON inventory_stock FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner" ON inventory_stock FOR DELETE TO authenticated USING (get_user_role() = 'owner');

CREATE POLICY "Enable read access" ON box_stock FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert" ON box_stock FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update" ON box_stock FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner" ON box_stock FOR DELETE TO authenticated USING (get_user_role() = 'owner');

-- 5. Owner Only Tables
CREATE POLICY "Enable read for all authenticated users" ON metal_purchases FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON metal_purchases FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for all authenticated users" ON metal_purchases FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner only" ON metal_purchases FOR DELETE TO authenticated USING (get_user_role() = 'owner');
CREATE POLICY "Owner full access" ON invoices FOR ALL TO authenticated USING (get_user_role() = 'owner');
CREATE POLICY "Owner full access" ON invoice_items FOR ALL TO authenticated USING (get_user_role() = 'owner');
CREATE POLICY "Owner full access" ON payments FOR ALL TO authenticated USING (get_user_role() = 'owner');
CREATE POLICY "Owner full access" ON customers FOR ALL TO authenticated USING (get_user_role() = 'owner');
CREATE POLICY "Owner full access" ON business_settings FOR ALL TO authenticated USING (get_user_role() = 'owner');

-- 6. Monthly Settlements (Manager SELECT only, Owner FULL)
CREATE POLICY "Manager read access" ON monthly_settlements FOR SELECT TO authenticated USING (true);
CREATE POLICY "Owner full access" ON monthly_settlements FOR ALL TO authenticated USING (get_user_role() = 'owner');

-- 7. Box Types (Manager SELECT only, Owner FULL)
CREATE POLICY "Manager read access" ON box_types FOR SELECT TO authenticated USING (true);
CREATE POLICY "Owner full access" ON box_types FOR ALL TO authenticated USING (get_user_role() = 'owner');

-- 8. Scrap Log
CREATE POLICY "Enable read for all authenticated users" ON scrap_log FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON scrap_log FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for owner only" ON scrap_log FOR UPDATE TO authenticated USING (get_user_role() = 'owner');
CREATE POLICY "Enable delete for owner only" ON scrap_log FOR DELETE TO authenticated USING (get_user_role() = 'owner');

-- Set up storage bucket (if it doesn't exist)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('design-photos', 'design-photos', true, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp'])
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public, file_size_limit = EXCLUDED.file_size_limit, allowed_mime_types = EXCLUDED.allowed_mime_types;

-- Set up storage RLS
CREATE POLICY "Public read access for design-photos" ON storage.objects FOR SELECT USING (bucket_id = 'design-photos');
CREATE POLICY "Authenticated users can upload to design-photos" ON storage.objects FOR INSERT TO authenticated WITH CHECK (bucket_id = 'design-photos');
CREATE POLICY "Owner can update design-photos" ON storage.objects FOR UPDATE TO authenticated USING (bucket_id = 'design-photos' AND get_user_role() = 'owner');
CREATE POLICY "Owner can delete design-photos" ON storage.objects FOR DELETE TO authenticated USING (bucket_id = 'design-photos' AND get_user_role() = 'owner');

-- RPC Functions
CREATE OR REPLACE FUNCTION get_karigar_metal_balance(p_worker_id UUID)
RETURNS NUMERIC AS $$
DECLARE
  v_total_issued NUMERIC(10,3);
  v_total_returned NUMERIC(10,3);
BEGIN
  -- Get total metal issued
  SELECT COALESCE(SUM(weight_kg), 0) INTO v_total_issued
  FROM karigar_metal_given
  WHERE worker_id = p_worker_id;

  -- Get total metal returned (received + rejection + scrap)
  SELECT COALESCE(SUM(COALESCE(weight_received_kg, 0) + COALESCE(rejection_weight_kg, 0) + COALESCE(scrap_weight_kg, 0)), 0) INTO v_total_returned
  FROM stage_transactions
  WHERE worker_id = p_worker_id AND stage = 'raw_bangles';

  RETURN v_total_issued - v_total_returned;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
