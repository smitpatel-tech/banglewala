import 'dart:io';
import 'package:supabase/supabase.dart';

void main() async {
  const String supabaseUrl = 'https://vwxatsubhqcztckxfevw.supabase.co';
  const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZ3eGF0c3ViaHFjenRja3hmZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjI0NDEsImV4cCI6MjA5NDQ5ODQ0MX0.9LwS72Xw-rqo2qv2mX5lrlC3DBRedM84wOUjzQ8N5pk';

  final client = SupabaseClient(supabaseUrl, supabaseAnonKey);

  try {
    final response = await client.from('stage_transactions').insert({
      'id': 'BLT-001',
      'worker_id': '00000000-0000-0000-0000-000000000000',
      'transaction_type': 'give',
      'stage': 'raw_bangles',
      'status': 'active',
      'transaction_date': DateTime.now().toIso8601String(),
    });
    print('Inserted: $response');
  } catch (e) {
    print('Error: $e');
  }
  exit(0);
}
