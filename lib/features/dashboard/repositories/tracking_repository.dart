import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/batch_tracking_model.dart';

class TrackingRepository {
  final SupabaseClient _client;

  /// Inject [SupabaseClient] rather than relying on the static singleton,
  /// so this repository can be tested without a live Supabase connection.
  TrackingRepository({required SupabaseClient client}) : _client = client;

  /// Fetch and group view rows into tree-structured [BatchTrackingModel]s.
  Future<List<BatchTrackingModel>> getBatches({bool activeOnly = true}) async {
    var query = _client
        .from('batch_tracking_view')
        .select()
        .neq('raw_status', 'cancelled')
        .order('raw_given_date', ascending: false);

    final res = await query;

    // Group flat rows by master_batch_id
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in res) {
      final id = row['master_batch_id'] as String;
      grouped.putIfAbsent(id, () => []).add(row);
    }

    final batches = grouped.values
        .map((rows) => BatchTrackingModel.fromRows(rows))
        .toList();

    if (activeOnly) {
      return batches.where((b) => !b.isFullyCompleted).toList();
    }
    return batches;
  }

  Future<List<BatchTrackingModel>> getActiveBatches() => getBatches(activeOnly: true);
  Future<List<BatchTrackingModel>> getCompletedBatches() => getBatches(activeOnly: false)
      .then((all) => all.where((b) => b.isFullyCompleted).toList());
}
