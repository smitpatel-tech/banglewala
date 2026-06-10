import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../../dashboard/providers/tracking_providers.dart';

final unpackedBatchesProvider = Provider<AsyncValue<List<BatchTrackingModel>>>((ref) {
  final activeBatchesAsync = ref.watch(activeBatchesProvider);

  return activeBatchesAsync.whenData((batches) {
    return batches
        .where((batch) => batch.currentStage == TrackingStage.packaging && batch.packagingEntries.isEmpty)
        .toList();
  });
});

final activePackagingBatchesProvider = Provider<AsyncValue<List<BatchTrackingModel>>>((ref) {
  final activeBatchesAsync = ref.watch(activeBatchesProvider);

  return activeBatchesAsync.whenData((batches) {
    return batches
        .where((batch) => batch.currentStage == TrackingStage.packaging && batch.packagingEntries.any((e) => e.isActive))
        .toList();
  });
});
