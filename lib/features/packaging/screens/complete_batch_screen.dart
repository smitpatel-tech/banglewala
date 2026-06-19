import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/constants/app_colors.dart';
import '../../dashboard/models/batch_tracking_model.dart';
import '../providers/packaging_types_provider.dart';
import '../models/batch_packaging_entry_model.dart';

class CompletePackagingScreen extends ConsumerStatefulWidget {
  final BatchTrackingModel batch;

  const CompletePackagingScreen({super.key, required this.batch});

  @override
  ConsumerState<CompletePackagingScreen> createState() => _CompletePackagingScreenState();
}

class _CompletePackagingScreenState extends ConsumerState<CompletePackagingScreen> {
  final _formKey = GlobalKey<FormState>();

  /// Entry ID -> Size -> TextEditingController
  final Map<String, Map<String, TextEditingController>> _rejCtrls = {};
  final TextEditingController _weightCtrl = TextEditingController();
  
  bool _initialized = false;

  @override
  void dispose() {
    _weightCtrl.dispose();
    for (final sizeMap in _rejCtrls.values) {
      for (final ctrl in sizeMap.values) {
        ctrl.dispose();
      }
    }
    super.dispose();
  }

  void _initCtrls(List<BatchPackagingEntryModel> entries) {
    if (_initialized) return;
    for (final entry in entries) {
      final sizeMap = <String, TextEditingController>{};
      for (final size in entry.sizeJodiPackaged.keys) {
        sizeMap[size] = TextEditingController();
      }
      _rejCtrls[entry.id] = sizeMap;
    }
    _initialized = true;
  }

  Future<void> _submit(List<BatchPackagingEntryModel> entries) async {
    if (!_formKey.currentState!.validate()) return;

    final totalRejWeight = double.tryParse(_weightCtrl.text) ?? 0.0;
    final entriesData = <Map<String, dynamic>>[];
    final globalSizeRej = <String, int>{};

    for (final entry in entries) {
      final sizeMap = _rejCtrls[entry.id]!;
      final sizeJodiRejected = <String, int>{};
      double entryTotalRej = 0;

      for (final entryItem in sizeMap.entries) {
        final size = entryItem.key;
        final rej = double.tryParse(entryItem.value.text) ?? 0;
        if (rej > 0) {
          sizeJodiRejected[size] = rej.toInt();
          entryTotalRej += rej;
          globalSizeRej[size] = (globalSizeRej[size] ?? 0) + rej.toInt();
        }
      }

      entriesData.add({
        'id': entry.id,
        'size_jodi_rejected': sizeJodiRejected,
        'total_jodis_rejected': entryTotalRej,
      });
    }

    final packTxId = widget.batch.packagingEntries
        .firstWhere(
          (e) => e.isActive,
          orElse: () => widget.batch.packagingEntries.first,
        )
        .id;

    final ok = await ref.read(packBatchActionProvider.notifier).completePackaging(
      masterBatchId: widget.batch.masterBatchId,
      packTxId: packTxId,
      totalRejectionWeight: totalRejWeight,
      sizeRejectionJodi: globalSizeRej,
      date: DateTime.now(),
      entriesData: entriesData,
    );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Packaging finished successfully! ✓'),
        backgroundColor: AppColors.success,
      ));
      context.pop();
    } else {
      final err = ref.read(packBatchActionProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(formatNetworkError(err)),
        backgroundColor: AppColors.error,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final entriesAsync = ref.watch(batchPackagingEntriesProvider(widget.batch.masterBatchId));
    final isSubmitting = ref.watch(packBatchActionProvider).isLoading;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Finish Packaging',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        centerTitle: true,
      ),
      body: entriesAsync.when(
        data: (entries) {
          if (entries.isEmpty) {
            return const Center(child: Text('No packaging entries found.'));
          }
          
          // Use Future.microtask to init controllers safely without setstate in build
          if (!_initialized) {
            Future.microtask(() => setState(() => _initCtrls(entries)));
            return const SizedBox.shrink();
          }

          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildBatchHeader(),
                ...entries.map((entry) => _buildEntrySection(entry)),
                
                const SizedBox(height: 24),
                const Text('Total Rejection Weight (Grams)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _weightCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    hintText: 'e.g. 15.5',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),

                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: isSubmitting ? null : () => _submit(entries),
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle_outline),
                  label: Text(isSubmitting ? 'Finishing...' : 'Finish Packaging',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.stagePackaging,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.stagePackaging)),
        error: (err, _) => Center(child: Text(formatNetworkError(err))),
      ),
    );
  }

  Widget _buildBatchHeader() {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.batch.designImage != null && widget.batch.designImage!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: widget.batch.designImage!,
                width: 70,
                height: 70,
                fit: BoxFit.cover,
              ),
            )
          else
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: AppColors.stagePackaging.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.inventory_2_outlined, color: AppColors.stagePackaging, size: 32),
            ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Text(
                    widget.batch.batchLabel,
                    style: const TextStyle(
                      fontFamily: 'Courier',
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: AppColors.primary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.batch.designName ?? 'Unknown Design',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                ),
                if (widget.batch.designNumber != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'No. ${widget.batch.designNumber}',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEntrySection(BatchPackagingEntryModel entry) {
    final sizeMap = _rejCtrls[entry.id];
    if (sizeMap == null || sizeMap.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_rounded, size: 20, color: AppColors.stagePackaging),
              const SizedBox(width: 8),
              Text(
                entry.packagingTypeName ?? 'Unknown',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ],
          ),
          const Divider(),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(flex: 2, child: Text('Size', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary))),
              Expanded(flex: 3, child: Text('Packaged', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary))),
              Expanded(flex: 3, child: Text('Rejected', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary))),
            ],
          ),
          const SizedBox(height: 8),
          ...sizeMap.entries.map((item) {
            final size = item.key;
            final packaged = entry.sizeJodiPackaged[size] ?? 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(flex: 2, child: Text(size, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Expanded(
                    flex: 3, 
                    child: Text(
                      packaged.toStringAsFixed(packaged.truncateToDouble() == packaged ? 0 : 1), 
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.stagePackaging, fontWeight: FontWeight.bold),
                    )
                  ),
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 40,
                      child: TextFormField(
                        controller: item.value,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.right,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
