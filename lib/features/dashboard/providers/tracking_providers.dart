import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/supabase_service.dart';
import '../models/batch_tracking_model.dart';
import '../repositories/tracking_repository.dart';

final trackingRepositoryProvider = Provider<TrackingRepository>((ref) {
  return TrackingRepository(client: SupabaseService.client);
});

// ── Realtime-backed batch stream ──────────────────────────────────────────────
//
// Uses Supabase Realtime to listen for changes on stage_transactions and
// batch_packaging_entries. Any INSERT/UPDATE/DELETE auto-triggers a re-fetch
// so every screen in the app updates without a manual pull-to-refresh.

final activeBatchesProvider = StreamProvider<List<BatchTrackingModel>>((ref) {
  final repo = ref.watch(trackingRepositoryProvider);

  // Seed with an initial fetch immediately
  return _batchRealtimeStream(repo, activeOnly: true);
});

final completedBatchesProvider = StreamProvider<List<BatchTrackingModel>>((ref) {
  final repo = ref.watch(trackingRepositoryProvider);
  return _batchRealtimeStream(repo, activeOnly: false)
      .map((all) => all.where((b) => b.isFullyCompleted).toList());
});

/// A stream that:
/// 1. Emits the current batch list immediately.
/// 2. Re-fetches and emits a new list whenever stage_transactions or
///    batch_packaging_entries change in the database.
Stream<List<BatchTrackingModel>> _batchRealtimeStream(
  TrackingRepository repo, {
  required bool activeOnly,
}) async* {
  // 1. Emit current data immediately so the UI renders fast.
  yield await repo.getBatches(activeOnly: activeOnly);

  // 2. A broadcast StreamController that fires whenever Supabase sends an event.
  final controller = StreamController<void>.broadcast();

  // 3. Create a Supabase Realtime channel and listen to both tables that
  //    drive batch state changes.
  final channelName = 'batch_tracking_${activeOnly ? 'active' : 'all'}';
  final channel = SupabaseService.client
      .channel(channelName)
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'stage_transactions',
        callback: (_) => controller.add(null),
      )
      .onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'batch_packaging_entries',
        callback: (_) => controller.add(null),
      )
      .subscribe();

  // 4. On every realtime event, re-fetch from DB and yield the new list.
  //    Debounce rapid consecutive events into a single re-fetch.
  DateTime? lastFetch;
  await for (final _ in controller.stream) {
    final now = DateTime.now();
    final prev = lastFetch;
    if (prev != null && now.difference(prev) < const Duration(milliseconds: 300)) {
      await Future.delayed(const Duration(milliseconds: 350));
    }
    lastFetch = DateTime.now();
    yield await repo.getBatches(activeOnly: activeOnly);
  }

  // 5. Clean up when the provider is disposed.
  await channel.unsubscribe();
  await controller.close();
}
