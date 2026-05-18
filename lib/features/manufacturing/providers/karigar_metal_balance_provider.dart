import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final karigarMetalBalanceProvider = FutureProvider.family<double, String>((ref, workerId) async {
  final supabase = Supabase.instance.client;

  // Get total metal given to this worker
  final givenResponse = await supabase
      .from('karigar_metal_given')
      .select('weight_kg')
      .eq('worker_id', workerId);

  double totalGiven = 0.0;
  for (final row in givenResponse) {
    totalGiven += (row['weight_kg'] as num?)?.toDouble() ?? 0.0;
  }

  // Get total metal assigned to this worker in stage transactions
  final assignedResponse = await supabase
      .from('stage_transactions')
      .select('weight_given_kg')
      .eq('worker_id', workerId)
      .eq('stage', 'raw_bangles')
      .not('weight_given_kg', 'is', null);

  double totalAssigned = 0.0;
  for (final row in assignedResponse) {
    totalAssigned += (row['weight_given_kg'] as num?)?.toDouble() ?? 0.0;
  }

  // The net balance is the metal given minus the metal already assigned
  return totalGiven - totalAssigned;
});
