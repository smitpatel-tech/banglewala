 import 'package:supabase/supabase.dart';

void main() async {
  final supabaseUrl = 'https://vwxatsubhqcztckxfevw.supabase.co';
  final supabaseKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZ3eGF0c3ViaHFjenRja3hmZXZ3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjI0NDEsImV4cCI6MjA5NDQ5ODQ0MX0.9LwS72Xw-rqo2qv2mX5lrlC3DBRedM84wOUjzQ8N5pk';
  
  final supabase = SupabaseClient(supabaseUrl, supabaseKey);

  try {
    // Authenticate
    await supabase.auth.signInWithPassword(
      email: 'owner2@banglewala.com',
      password: 'password123',
    );
    print('Logged in successfully');

    // Get a design
    final designRes = await supabase.from('designs').select('id, name_en, design_number').limit(1).single();
    final designId = designRes['id'];
    print('Using design: ${designRes['name_en']}');

    // Get a worker
    final workerRes = await supabase.from('workers').select('id').limit(1).single();
    final workerId = workerRes['id'];

    // 1. Raw Stage
    final rawRes = await supabase.from('stage_transactions').insert({
      'stage': 'raw_bangles',
      'transaction_type': 'give',
      'worker_id': workerId,
      'design_id': designId,
      'status': 'completed',
      'weight_given': 500,
      'weight_received': 490,
      'transaction_date': DateTime.now().subtract(Duration(days: 4)).toIso8601String(),
      'receive_date': DateTime.now().subtract(Duration(days: 3)).toIso8601String(),
    }).select().single();
    final rawId = rawRes['id'];
    print('Created Raw Stage');
    
    // 2. Polish Stage
    final polishRes = await supabase.from('stage_transactions').insert({
      'stage': 'polish',
      'transaction_type': 'give',
      'source_batch_id': rawId,
      'worker_id': workerId,
      'status': 'completed',
      'weight_given': 490,
      'weight_received': 480,
      'transaction_date': DateTime.now().subtract(Duration(days: 3)).toIso8601String(),
      'receive_date': DateTime.now().subtract(Duration(days: 2)).toIso8601String(),
    }).select().single();
    final polishId = polishRes['id'];
    print('Created Polish Stage');

    // 3. Gold Stage
    final goldRes = await supabase.from('stage_transactions').insert({
      'stage': 'gold',
      'transaction_type': 'give',
      'source_batch_id': polishId,
      'worker_id': workerId,
      'status': 'completed',
      'weight_given': 480,
      'weight_received': 485,
      'transaction_date': DateTime.now().subtract(Duration(days: 2)).toIso8601String(),
      'receive_date': DateTime.now().subtract(Duration(days: 1)).toIso8601String(),
    }).select().single();
    final goldId = goldRes['id'];
    print('Created Gold Stage');

    // 4. Mena Stage
    final menaRes = await supabase.from('stage_transactions').insert({
      'stage': 'mena',
      'transaction_type': 'give',
      'source_batch_id': goldId,
      'worker_id': workerId,
      'status': 'completed',
      'weight_given': 485,
      'weight_received': 485,
      'transaction_date': DateTime.now().subtract(Duration(hours: 24)).toIso8601String(),
      'receive_date': DateTime.now().subtract(Duration(hours: 12)).toIso8601String(),
    }).select().single();
    final menaId = menaRes['id'];
    print('Created Mena Stage');

    print('Successfully created dummy batch ready for packaging!');

  } catch (e) {
    print('Failed: $e');
  }
}
