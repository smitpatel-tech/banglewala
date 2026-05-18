-- Drop existing policies
DROP POLICY IF EXISTS "Enable read for all authenticated users" ON stage_transactions;
DROP POLICY IF EXISTS "Enable insert for all authenticated users" ON stage_transactions;
DROP POLICY IF EXISTS "Enable update for all authenticated users" ON stage_transactions;
DROP POLICY IF EXISTS "Enable delete for owner only" ON stage_transactions;

-- Drop and recreate the table to match the Dart app's expectations
DROP TABLE IF EXISTS stage_transactions;

CREATE TABLE stage_transactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  worker_id UUID NOT NULL REFERENCES workers(id),
  transaction_type TEXT NOT NULL CHECK (transaction_type IN ('give', 'receive')),
  stage TEXT NOT NULL CHECK (stage IN ('raw_bangles', 'polish', 'gold', 'mena')),
  weight_given NUMERIC(10,3),
  weight_received NUMERIC(10,3),
  jodi_given INTEGER,
  jodi_received INTEGER,
  rate NUMERIC(10,2),
  amount_payable NUMERIC(12,2),
  is_paid BOOLEAN DEFAULT FALSE,
  notes TEXT,
  created_by UUID REFERENCES profiles(id),
  transaction_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Re-enable RLS
ALTER TABLE stage_transactions ENABLE ROW LEVEL SECURITY;

-- Setup RLS Policies
CREATE POLICY "Enable read for all authenticated users" ON stage_transactions FOR SELECT TO authenticated USING (true);
CREATE POLICY "Enable insert for all authenticated users" ON stage_transactions FOR INSERT TO authenticated WITH CHECK (true);
CREATE POLICY "Enable update for all authenticated users" ON stage_transactions FOR UPDATE TO authenticated USING (true);
CREATE POLICY "Enable delete for owner only" ON stage_transactions FOR DELETE TO authenticated USING (get_user_role() = 'owner');
