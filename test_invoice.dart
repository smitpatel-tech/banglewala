import 'dart:io';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'lib/core/constants/supabase_constants.dart';

void main() async {
  await dotenv.load(fileName: ".env");
  await Supabase.initialize(
    url: SupabaseConstants.supabaseUrl,
    anonKey: SupabaseConstants.supabaseAnonKey,
  );
  
  final client = Supabase.instance.client;
  
  try {
    final result = await client.rpc('create_invoice_atomic', params: {
      'p_invoice_data': {
        'customer_id': '00000000-0000-0000-0000-000000000000',
        'date': '2026-06-18',
        'subtotal': 2750.0,
        'cgst_amount': 41.25,
        'sgst_amount': 41.25,
        'igst_amount': 0.0,
        'total': 2832.50,
        'is_intrastate': true,
        'status': 'active'
      },
      'p_items': [
        {
          'description': 'Imitation bangles',
          'hsn_code': '7117',
          'size': '2/4',
          'unit': 'Jodi',
          'quantity': 50.0,
          'rate': 55.0,
          'taxable_amount': 2750.0,
          'gst_rate': 3.0,
          'gst_amount': 82.50,
          'total': 2832.50,
          'total_amount': 2832.50,
          'sort_order': 0,
          'design_id': null
        }
      ]
    });
    print('SUCCESS: $result');
  } catch (e) {
    print('ERROR: $e');
  }
  exit(0);
}
