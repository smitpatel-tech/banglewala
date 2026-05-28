import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/batch_tracking_model.dart';
import '../repositories/tracking_repository.dart';

final trackingRepositoryProvider = Provider<TrackingRepository>((ref) {
  return TrackingRepository();
});

final activeBatchesProvider = FutureProvider<List<BatchTrackingModel>>((ref) async {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.getActiveBatches();
});

final completedBatchesProvider = FutureProvider<List<BatchTrackingModel>>((ref) async {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.getCompletedBatches();
});
