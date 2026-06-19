import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';

import '../../dashboard/models/batch_tracking_model.dart';
import '../models/batch_packaging_entry_model.dart';
import '../models/packaging_type_model.dart';
import '../providers/packaging_types_provider.dart';

/// Packaging form screen. Shows for a single batch.
/// Allows user to allocate jodis across packaging types and record rejections.
class StartPackagingScreen extends ConsumerStatefulWidget {
  final BatchTrackingModel batch;

  const StartPackagingScreen({super.key, required this.batch});

  @override
  ConsumerState<StartPackagingScreen> createState() => _StartPackagingScreenState();
}

class _StartPackagingScreenState extends ConsumerState<StartPackagingScreen> {
  final _formKey = GlobalKey<FormState>();

  DateTime _packagingDate = DateTime.now();

  /// Each "allocation row" represents one packaging-type entry.
  final List<_AllocationRow> _rows = [];

  BatchTrackingModel get _batch => widget.batch;

  /// Jodis already allocated (packed or in-progress) across all entries.
  Map<String, double> get _alreadyPackedSizeJodis {
    final packed = <String, double>{};
    for (final entry in _batch.allPackagingEntries) {
      entry.sizeJodiPackaged.forEach((size, count) {
        packed[size] = (packed[size] ?? 0) + count;
      });
    }
    return packed;
  }

  /// Jodis already REJECTED across all packaging entries.
  Map<String, double> get _alreadyRejectedSizeJodis {
    final rejected = <String, double>{};
    for (final entry in _batch.allPackagingEntries) {
      entry.sizeJodiRejected.forEach((size, count) {
        rejected[size] = (rejected[size] ?? 0) + count;
      });
    }
    return rejected;
  }

  /// Size → REMAINING jodis available for this packaging run.
  /// = Mena received − already packed − already rejected.
  /// This is the correct value to show in the form for partial-batch runs.
  Map<String, double> get _availableSizeJodis {
    if (_batch.menaEntries.isEmpty) return {};
    final last = _batch.menaEntries.last;
    final base = Map<String, double>.from(last.effectiveSizeJodis);

    // Subtract already-packed jodis
    _alreadyPackedSizeJodis.forEach((size, count) {
      base[size] = (base[size] ?? 0) - count;
      if ((base[size] ?? 0) <= 0) base.remove(size);
    });

    // Subtract already-rejected jodis
    _alreadyRejectedSizeJodis.forEach((size, count) {
      base[size] = (base[size] ?? 0) - count;
      if ((base[size] ?? 0) <= 0) base.remove(size);
    });

    return base;
  }

  double get _totalAvailableJodis =>
      _availableSizeJodis.values.fold(0.0, (a, b) => a + b);

  double get _totalAllocatedJodis {
    double total = 0;
    for (final row in _rows) {
      total += row.totalPackagedJodis;
    }
    return total;
  }

  double get _remainingJodis => _totalAvailableJodis - _totalAllocatedJodis;

  void _addRow(PackagingTypeModel type) {
    // Only allow one row per packaging type.
    if (_rows.any((r) => r.typeId == type.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${type.name}" is already added.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.warning,
        ),
      );
      return;
    }
    setState(() {
      _rows.add(_AllocationRow(
        typeId: type.id,
        typeName: type.name,
        sizes: _availableSizeJodis.keys.toList(),
        availableSizeJodis: _availableSizeJodis,
      ));
    });
  }

  void _removeRow(int index) {
    setState(() => _rows.removeAt(index));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_rows.isEmpty) {
      _snack('Add at least one packaging type allocation.', isError: true);
      return;
    }
    if (_totalAllocatedJodis > _totalAvailableJodis + 0.001) {
      _snack('Total allocated jodis exceeds available jodis.', isError: true);
      return;
    }

    final profile = ref.read(currentProfileProvider);
    final notifier = ref.read(packBatchActionProvider.notifier);

    final entries = <BatchPackagingEntryModel>[];

    for (final row in _rows) {
      final sizePackaged = <String, double>{};

      for (final size in row.sizes) {
        final packed = double.tryParse(row.packCtrl[size]?.text ?? '') ?? 0;
        if (packed > 0) sizePackaged[size] = packed;
      }

      final totalPackaged =
          sizePackaged.values.fold<double>(0, (a, b) => a + b);

      if (totalPackaged == 0) continue;

      entries.add(BatchPackagingEntryModel(
        id: const Uuid().v4(),
        masterBatchId: _batch.masterBatchId,
        packagingTypeId: row.typeId,
        packagingTypeName: row.typeName,
        workerId: null,
        workerName: null,
        sizeJodiPackaged: sizePackaged,
        sizeJodiRejected: const {},
        totalJodisPackaged: totalPackaged,
        totalJodisRejected: 0,
        packagingDate: _packagingDate,
        createdBy: profile?.id,
        createdAt: DateTime.now(),
      ));
    }

    if (entries.isEmpty) {
      _snack('No jodis packaged.', isError: true);
      return;
    }

    final sourceMenaId = _batch.menaEntries.last.id;

    final ok = await notifier.startPackaging(
      masterBatchId: _batch.masterBatchId,
      sourceMenaId: sourceMenaId,
      workerId: null,
      userId: profile!.id,
      date: _packagingDate,
      entries: entries,
    );

    if (!mounted) return;

    if (ok) {
      _snack('Packaging started successfully! ✓');
      context.pop();
    } else {
      final err = ref.read(packBatchActionProvider).error;
      _snack(formatNetworkError(err), isError: true);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? AppColors.error : AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  void dispose() {
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typesAsync = ref.watch(packagingTypesProvider);
    final actionState = ref.watch(packBatchActionProvider);
    final isLoading = actionState.isLoading;

    // Guard: if all jodis have already been packed/rejected, show a message
    if (_totalAvailableJodis <= 0 && _batch.menaEntries.isNotEmpty) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.black87),
          title: const Text('Pack Batch',
              style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w700)),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle_rounded,
                    size: 72, color: AppColors.success.withValues(alpha: 0.7)),
                const SizedBox(height: 16),
                const Text(
                  'All jodis have been packed!',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'There are no remaining jodis to allocate for this batch. '  
                  'Use "Move to Stock" to finalise it.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => context.pop(),
                  child: const Text('Go Back'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pack Batch',
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
            Text(
              _batch.batchLabel,
              style: const TextStyle(
                color: AppColors.stagePackaging,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          children: [
            // ── Summary Card ─────────────────────────────────────────────────
            _SummaryCard(
              batch: _batch,
              totalAvailable: _totalAvailableJodis,
              totalAllocated: _totalAllocatedJodis,
              remaining: _remainingJodis,
              availableSizeJodis: _availableSizeJodis,
            ),
            const SizedBox(height: 20),



            // ── Date ─────────────────────────────────────────────────────────
            _sectionLabel('Packaging Date'),
            const SizedBox(height: 8),
            _DatePicker(
              value: _packagingDate,
              onChanged: (d) => setState(() => _packagingDate = d),
            ),

            const SizedBox(height: 24),

            // ── Allocation Rows ───────────────────────────────────────────────
            _sectionLabel('Packaging Allocations *'),
            const SizedBox(height: 12),

            // Add-type row
            typesAsync.when(
              data: (types) => _AddTypeButton(
                types: types,
                onSelected: _addRow,
              ),
              loading: () => const LinearProgressIndicator(
                  color: AppColors.stagePackaging),
              error: (e, _) => const SizedBox.shrink(),
            ),

            const SizedBox(height: 12),

            if (_rows.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.stagePackaging.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.stagePackaging.withValues(alpha: 0.2),
                    style: BorderStyle.solid,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        color: AppColors.stagePackaging.withValues(alpha: 0.6),
                        size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Tap "Add Packaging Type" to start allocating jodis.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Allocation rows
            ..._rows.asMap().entries.map((e) {
              final index = e.key;
              final row = e.value;
              return _AllocationRowWidget(
                key: ValueKey(row.typeId),
                row: row,
                availableSizeJodis: _availableSizeJodis,
                onRemove: () => _removeRow(index),
                onChanged: () => setState(() {}),
                enabled: !isLoading,
              );
            }),

            const SizedBox(height: 32),

            // ── Submit ────────────────────────────────────────────────────────
            SizedBox(
              height: 54,
              child: FilledButton.icon(
                onPressed: isLoading ? null : _submit,
                icon: isLoading
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  isLoading ? 'Saving...' : 'Confirm Packaging',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.stagePackaging,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }


  Widget _sectionLabel(String label) => Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
          letterSpacing: 0.8,
        ),
      );
}

// ── Data class for each allocation row ───────────────────────────────────────

class _AllocationRow {
  final String typeId;
  final String typeName;
  final List<String> sizes;

  /// size → packaged jodi controllers (pre-filled with available count)
  final Map<String, TextEditingController> packCtrl = {};

  _AllocationRow({
    required this.typeId,
    required this.typeName,
    required this.sizes,
    Map<String, double> availableSizeJodis = const {},
  }) {
    for (final size in sizes) {
      final available = availableSizeJodis[size] ?? 0;
      // Pre-fill with available jodi count (formatted without trailing .0 for whole numbers)
      final defaultText = available > 0
          ? (available.truncateToDouble() == available
              ? available.toInt().toString()
              : available.toStringAsFixed(1))
          : '';
      packCtrl[size] = TextEditingController(text: defaultText);
    }
  }

  double get totalPackagedJodis =>
      packCtrl.values.fold(0, (a, c) => a + (double.tryParse(c.text) ?? 0));

  void dispose() {
    for (final c in packCtrl.values) {
      c.dispose();
    }
  }
}

// ── Add-type floating button ─────────────────────────────────────────────────

class _AddTypeButton extends StatelessWidget {
  final List<PackagingTypeModel> types;
  final void Function(PackagingTypeModel) onSelected;

  const _AddTypeButton({required this.types, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    if (types.isEmpty) {
      return const Text(
        'No packaging types found. Go to "Packaging Types" tab to add some.',
        style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
      );
    }
    return OutlinedButton.icon(
      onPressed: () => showModalBottomSheet(
        context: context,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => _TypePickerSheet(types: types, onSelected: onSelected),
      ),
      icon: const Icon(Icons.add_rounded),
      label: const Text('Add Packaging Type'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.stagePackaging,
        side: const BorderSide(color: AppColors.stagePackaging),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }
}

class _TypePickerSheet extends StatelessWidget {
  final List<PackagingTypeModel> types;
  final void Function(PackagingTypeModel) onSelected;

  const _TypePickerSheet({required this.types, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 16),
        const Text(
          'Select Packaging Type',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 12),
        const Divider(height: 1),
        ...types.map(
          (type) => ListTile(
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.stagePackaging.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.inventory_2_rounded,
                  color: AppColors.stagePackaging, size: 20),
            ),
            title: Text(type.name,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(
              type.pricePerJodi == 0
                  ? 'Free'
                  : '₹${type.pricePerJodi.toStringAsFixed(2)} / jodi',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () {
              Navigator.pop(context);
              onSelected(type);
            },
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

// ── Allocation row widget ─────────────────────────────────────────────────────

class _AllocationRowWidget extends StatelessWidget {
  final _AllocationRow row;
  final Map<String, double> availableSizeJodis;
  final VoidCallback onRemove;
  final VoidCallback onChanged;
  final bool enabled;

  const _AllocationRowWidget({
    super.key,
    required this.row,
    required this.availableSizeJodis,
    required this.onRemove,
    required this.onChanged,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    final totalPacked = row.totalPackagedJodis;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: AppColors.stagePackaging.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Theme(
        data: ThemeData(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.stagePackaging.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.inventory_2_rounded,
                    color: AppColors.stagePackaging, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  row.typeName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(left: 34, top: 2),
            child: Text(
              '${totalPacked.toStringAsFixed(totalPacked.truncateToDouble() == totalPacked ? 0 : 1)} packed',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          trailing: IconButton(
            icon:
                const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
            onPressed: onRemove,
            tooltip: 'Remove',
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 16),
                  // Header row
                  Row(
                    children: const [
                      SizedBox(width: 52),
                      Expanded(
                        child: Text('Packed Jodis',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (row.sizes.isEmpty)
                    _ManualEntry(row: row, onChanged: onChanged, enabled: enabled)
                  else
                    ...row.sizes.map((size) {
                      final available = availableSizeJodis[size] ?? 0;
                      if (available <= 0) return const SizedBox.shrink();
                      return _SizeRow(
                        size: size,
                        available: available,
                        packCtrl: row.packCtrl[size]!,
                        onChanged: onChanged,
                        enabled: enabled,
                      );
                    }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// If no size breakdown is available, show a single total jodi entry
class _ManualEntry extends StatelessWidget {
  final _AllocationRow row;
  final VoidCallback onChanged;
  final bool enabled;

  const _ManualEntry(
      {required this.row, required this.onChanged, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final packCtrl = row.packCtrl.putIfAbsent(
        'total', () => TextEditingController());
    return Row(
      children: [
        const SizedBox(
          width: 52,
          child: Text('Total',
              textAlign: TextAlign.center,
              style:
                  TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
        ),
        Expanded(
          child: _jodiField(packCtrl, onChanged, enabled, isReject: false),
        ),
      ],
    );
  }
}

class _SizeRow extends StatelessWidget {
  final String size;
  final double available;
  final TextEditingController packCtrl;
  final VoidCallback onChanged;
  final bool enabled;

  const _SizeRow({
    required this.size,
    required this.available,
    required this.packCtrl,
    required this.onChanged,
    required this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.stagePackaging.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              children: [
                Text(size,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.stagePackaging)),
                Text(
                  '${available.toStringAsFixed(available.truncateToDouble() == available ? 0 : 1)}J',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _jodiField(packCtrl, onChanged, enabled, isReject: false),
          ),
        ],
      ),
    );
  }
}

Widget _jodiField(
  TextEditingController ctrl,
  VoidCallback onChanged,
  bool enabled, {
  required bool isReject,
}) {
  return TextFormField(
    controller: ctrl,
    enabled: enabled,
    onChanged: (_) => onChanged(),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textAlign: TextAlign.center,
    style: TextStyle(
      fontWeight: FontWeight.w600,
      fontSize: 14,
      color: isReject ? AppColors.error : Colors.black87,
    ),
    decoration: InputDecoration(
      hintText: '0',
      hintStyle: const TextStyle(color: AppColors.textHint),
      isDense: true,
      filled: true,
      fillColor: isReject
          ? AppColors.error.withValues(alpha: 0.04)
          : AppColors.stagePackaging.withValues(alpha: 0.04),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isReject
              ? AppColors.error.withValues(alpha: 0.3)
              : AppColors.stagePackaging.withValues(alpha: 0.3),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isReject
              ? AppColors.error.withValues(alpha: 0.3)
              : AppColors.stagePackaging.withValues(alpha: 0.25),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(
          color: isReject ? AppColors.error : AppColors.stagePackaging,
          width: 1.5,
        ),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
    ),
    validator: (v) {
      final val = double.tryParse(v ?? '');
      if (v != null && v.isNotEmpty && (val == null || val < 0)) {
        return 'Invalid';
      }
      return null;
    },
  );
}

// ── Summary Card ─────────────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  final BatchTrackingModel batch;
  final double totalAvailable;
  final double totalAllocated;
  final double remaining;
  final Map<String, double> availableSizeJodis;

  const _SummaryCard({
    required this.batch,
    required this.totalAvailable,
    required this.totalAllocated,
    required this.remaining,
    required this.availableSizeJodis,
  });

  @override
  Widget build(BuildContext context) {
    final isOverAllocated = remaining < -0.001;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.stagePackaging,
            AppColors.stagePackaging.withValues(alpha: 0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.stagePackaging.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              Text(
                '${batch.designName ?? "Unknown"} • ${batch.designNumber ?? ""}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(
                label: 'Available',
                value: '${totalAvailable.toStringAsFixed(totalAvailable.truncateToDouble() == totalAvailable ? 0 : 1)} J',
                icon: Icons.layers_rounded,
              ),
              const SizedBox(width: 10),
              _StatChip(
                label: 'Allocated',
                value: '${totalAllocated.toStringAsFixed(totalAllocated.truncateToDouble() == totalAllocated ? 0 : 1)} J',
                icon: Icons.check_circle_outline_rounded,
              ),
              const SizedBox(width: 10),
              _StatChip(
                label: 'Remaining',
                value: '${remaining.abs().toStringAsFixed(remaining.abs().truncateToDouble() == remaining.abs() ? 0 : 1)} J',
                icon: isOverAllocated
                    ? Icons.warning_amber_rounded
                    : Icons.pending_outlined,
                isWarning: isOverAllocated,
              ),
            ],
          ),
          if (availableSizeJodis.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: availableSizeJodis.entries.map((e) {
                final j = e.value;
                if (j <= 0) return const SizedBox.shrink();
                return Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${e.key}: ${j.toStringAsFixed(j.truncateToDouble() == j ? 0 : 1)}J',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final bool isWarning;

  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
    this.isWarning = false,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isWarning
              ? Colors.orange.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white70, size: 12),
                const SizedBox(width: 4),
                Text(label,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w500)),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Date Picker ───────────────────────────────────────────────────────────────

class _DatePicker extends StatelessWidget {
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  const _DatePicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: value,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 1)),
        );
        if (picked != null) onChanged(picked);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined,
                size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 12),
            Text(
              DateFormat('dd MMMM yyyy').format(value),
              style: AppTextStyles.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
