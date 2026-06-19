import 'package:supabase/supabase.dart';

void main() async {
  final supabaseUrl = 'https://vwxatsubhqcztckxfevw.supabase.co';
  final supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZ3eGF0c3ViaHFjenRja3hmZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjI0NDEsImV4cCI6MjA5NDQ5ODQ0MX0.9LwS72Xw-rqo2qv2mX5lrlC3DBRedM84wOUjzQ8N5pk';
  
  final supabase = SupabaseClient(supabaseUrl, supabaseKey);

  try {
    await supabase.auth.signInWithPassword(
      email: 'owner2@banglewala.com',
      password: 'password123',
    );
    print('Logged in successfully');

    // Due to foreign key constraints, we delete in proper order:
    print('Deleting payments...');
    await supabase.from('payments').delete().neq('id', '00000000-0000-0000-0000-000000000000');
    
    print('Deleting invoice_items...');
    await supabase.from('invoice_items').delete().neq('id', '00000000-0000-0000-0000-000000000000');
    
    print('Deleting invoices...');
    await supabase.from('invoices').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('Deleting batch_packaging_entries...');
    await supabase.from('batch_packaging_entries').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('Deleting stage_transactions...');
    await supabase.from('stage_transactions').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('Deleting manual_stock_entries...');
    await supabase.from('manual_stock_entries').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('Deleting scrap_log...');
    await supabase.from('scrap_log').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('Deleting karigar_metal_given...');
    await supabase.from('karigar_metal_given').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('Deleting metal_purchases...');
    await supabase.from('metal_purchases').delete().neq('id', '00000000-0000-0000-0000-000000000000');

    print('All transactional data cleared successfully!');

  } catch (e) {
    print('Failed: $e');
  }
}
