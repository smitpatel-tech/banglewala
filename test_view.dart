import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'lib/core/constants/supabase_constants.dart';

void main() async {
  await dotenv.load(fileName: '.env');
  await Supabase.initialize(
    url: SupabaseConstants.supabaseUrl,
    anonKey: SupabaseConstants.supabaseAnonKey,
  );
  try {
    final client = Supabase.instance.client;
    final res = await client.from('invoices_outstanding').select().limit(1);
    print('SUCCESS: $res');
  } catch (e) {
    print('ERROR: $e');
  }
  exit(0);
}
