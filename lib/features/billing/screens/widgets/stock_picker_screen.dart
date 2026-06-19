import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../inventory/providers/stock_providers.dart';
import '../../models/invoice_item_model.dart';

/// Data model for a single size-row of a stock entry.
class StockItem {
  final String id;           // composite: '{stockEntryId}_{size}' or '{batchId}_{size}'
  final String stockEntryId; // manual_stock_entries UUID (empty for batches)
  final String masterBatchId; // factory batch ID (empty for manual entries)
  final String name;
  final String designNum;
  final String designId;
  final String batchLabel;
  final String size;
  final double quantity;
  final String unit;
  final String? imageUrl;

  const StockItem({
    required this.id,
    required this.stockEntryId,
    required this.masterBatchId,
    required this.name,
    required this.designNum,
    required this.designId,
    required this.batchLabel,
    required this.size,
    required this.quantity,
    required this.unit,
    this.imageUrl,
  });

  bool get isFactoryBatch => masterBatchId.isNotEmpty;
}

/// Full-screen stock picker pushed via [Navigator.push].
///
/// Returns `List<dynamic>` with two elements:
///   [0] `List<InvoiceItemModel>` — items to add
///   [1] `Map<String, Map<String, double>>` — deduction map {entryId → {size → qty}}
class StockPickerScreen extends ConsumerStatefulWidget {
  const StockPickerScreen({super.key});

  @override
  ConsumerState<StockPickerScreen> createState() =>
      _StockPickerScreenState();
}

class _StockPickerScreenState extends ConsumerState<StockPickerScreen> {
  final _searchCtrl = TextEditingController();
  final Map<String, double> _selectedQty = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _confirm(List<StockItem> items) {
    final invoiceItems = <InvoiceItemModel>[];
    // deductionMap key:
    //   manual entries: stockEntryId
    //   factory batches: 'BATCH:{masterBatchId}'
    final Map<String, Map<String, double>> deductionMap = {};
    int sortOrder = 0;

    for (final entry in _selectedQty.entries) {
      if (entry.value <= 0) continue;

      final stock = items.firstWhere(
        (s) => s.id == entry.key,
        orElse: () => const StockItem(
          id: '',
          stockEntryId: '',
          masterBatchId: '',
          name: '',
          designNum: '',
          designId: '',
          batchLabel: '',
          size: '',
          quantity: 0,
          unit: '',
        ),
      );
      if (stock.id.isEmpty) continue;

      final description = [stock.designNum, stock.name]
          .where((s) => s.isNotEmpty)
          .join(' — ');

      invoiceItems.add(
        InvoiceItemModel.draft(sortOrder: sortOrder).copyWith(
          description: description,
          designId: stock.designId.isNotEmpty ? stock.designId : null,
          designName: stock.name,
          quantity: entry.value,
          unit: stock.unit,
          size: stock.size,
        ),
      );
      sortOrder++;

      // For manual entries, key is the UUID. For factory batches, key is 'BATCH:{masterBatchId}'.
      if (stock.isFactoryBatch) {
        final key = 'BATCH:${stock.masterBatchId}';
        deductionMap.putIfAbsent(key, () => {});
        deductionMap[key]![stock.size] =
            (deductionMap[key]![stock.size] ?? 0) + entry.value;
      } else if (stock.stockEntryId.isNotEmpty) {
        deductionMap.putIfAbsent(stock.stockEntryId, () => {});
        deductionMap[stock.stockEntryId]![stock.size] =
            (deductionMap[stock.stockEntryId]![stock.size] ?? 0) +
                entry.value;
      }
    }

    if (mounted) {
      Navigator.of(context).pop(<dynamic>[invoiceItems, deductionMap]);
    }
  }

  List<StockItem> _buildAllItems(List<UnifiedStockItem> unifiedItems) {
    final List<StockItem> allItems = [];
    for (final item in unifiedItems) {
      item.sizesJodi.forEach((size, qty) {
        if (qty <= 0) return;
        final id = item.isManual
            ? '${item.manual!.id}_$size'
            : '${item.batch!.masterBatchId}_$size';
        allItems.add(StockItem(
          id: id,
          stockEntryId: item.isManual ? item.manual!.id : '',
          masterBatchId: item.isManual ? '' : item.batch!.masterBatchId,
          name: item.designName,
          designNum: item.designNumber,
          designId: item.isManual
              ? item.manual!.designId
              : (item.batch?.designId ?? ''),
          batchLabel: item.batchLabel ?? (item.isManual ? 'Manual' : ''),
          size: size,
          quantity: qty,
          unit: item.packagingTypeName,
          imageUrl: item.designPhotoUrl,
        ));
      });
    }
    return allItems;
  }

  String _fmtQty(double qty) {
    if (qty == qty.roundToDouble()) return qty.toInt().toString();
    return qty.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final rawBatchesAsync = ref.watch(stockBatchesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Select from Stock'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Search by design name, number, or size...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: AppColors.surfaceVariant,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          // Stock list
          Expanded(
            child: rawBatchesAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Error loading stock: $e',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.error)),
                ),
              ),
              data: (unifiedItems) {
                final allItems = _buildAllItems(unifiedItems);
                final query = _searchCtrl.text.toLowerCase();
                final filtered = allItems.where((item) {
                  return item.name.toLowerCase().contains(query) ||
                      item.designNum.toLowerCase().contains(query) ||
                      item.size.toLowerCase().contains(query) ||
                      item.batchLabel.toLowerCase().contains(query);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inventory_2_outlined,
                            size: 48, color: AppColors.textHint),
                        const SizedBox(height: 12),
                        Text('No stock found',
                            style: AppTextStyles.bodyMedium),
                        Text('Try a different search term',
                            style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary)),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  itemBuilder: (ctx, i) {
                    final item = filtered[i];
                    final selectedQty = _selectedQty[item.id] ?? 0;
                    final isSelected = selectedQty > 0;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (selectedQty == 0) {
                            _selectedQty[item.id] = item.quantity;
                          } else {
                            _selectedQty.remove(item.id);
                          }
                        });
                      },
                      child: _StockItemTile(
                        item: item,
                        selectedQty: selectedQty,
                        isSelected: isSelected,
                        onQtyChanged: (qty) {
                          setState(() {
                            if (qty <= 0) {
                              _selectedQty.remove(item.id);
                            } else {
                              _selectedQty[item.id] =
                                  qty.clamp(0, item.quantity);
                            }
                          });
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
          // Confirm bar
          rawBatchesAsync.maybeWhen(
            data: (unifiedItems) {
              final totalSelected =
                  _selectedQty.values.fold(0.0, (a, b) => a + b);
              final selectedCount =
                  _selectedQty.values.where((v) => v > 0).length;

              if (selectedCount > 0) {
                final allItems = _buildAllItems(unifiedItems);
                return Container(
                  padding:
                      const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      )
                    ],
                  ),
                  child: SafeArea(
                    child: FilledButton(
                      onPressed: () => _confirm(allItems),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        'Add $selectedCount item${selectedCount > 1 ? 's' : ''} · ${_fmtQty(totalSelected)} total qty',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Individual stock row tile.
class _StockItemTile extends StatelessWidget {
  final StockItem item;
  final double selectedQty;
  final bool isSelected;
  final ValueChanged<double> onQtyChanged;

  const _StockItemTile({
    required this.item,
    required this.selectedQty,
    required this.isSelected,
    required this.onQtyChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary.withValues(alpha: 0.06)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? AppColors.primary : AppColors.border,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                )
              ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Thumbnail
            if (item.imageUrl != null && item.imageUrl!.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: item.imageUrl!,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorWidget: (_, __, ___) => Container(
                    width: 50,
                    height: 50,
                    color: AppColors.surfaceVariant,
                    child: const Icon(Icons.image_not_supported,
                        size: 20, color: AppColors.textHint),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ] else ...[
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.image_outlined,
                    size: 20, color: AppColors.textHint),
              ),
              const SizedBox(width: 12),
            ],
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, style: AppTextStyles.bodyMediumMedium),
                  if (item.designNum.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text('#${item.designNum}',
                        style: AppTextStyles.caption
                            .copyWith(color: AppColors.primary)),
                  ],
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('Size: ${item.size}',
                            style: AppTextStyles.caption
                                .copyWith(fontSize: 10)),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Avail: ${_fmt(item.quantity)} ${item.unit}',
                        style: AppTextStyles.caption.copyWith(
                          color: item.quantity > 0
                              ? AppColors.success
                              : AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Qty selector
            if (isSelected)
              GestureDetector(
                onTap: () => _showQtyDialog(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    selectedQty.toInt().toString(),
                    style: AppTextStyles.bodyMediumMedium
                        .copyWith(color: Colors.white),
                  ),
                ),
              )
            else
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: AppColors.surfaceVariant,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add,
                    size: 18, color: AppColors.primary),
              ),
          ],
        ),
      ),
    );
  }

  void _showQtyDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController(
            text: selectedQty.toInt().toString());
        return AlertDialog(
          title: const Text('Enter Quantity'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: InputDecoration(
              hintText: 'Max: ${item.quantity.toInt()} ${item.unit}',
              suffixIcon: TextButton(
                onPressed: () =>
                    ctrl.text = item.quantity.toInt().toString(),
                child: const Text('MAX'),
              ),
            ),
            onSubmitted: (v) {
              final val = double.tryParse(v);
              if (val != null) onQtyChanged(val);
              Navigator.of(ctx).pop();
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final val = double.tryParse(ctrl.text);
                if (val != null) onQtyChanged(val);
                Navigator.of(ctx).pop();
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
  }

  String _fmt(double qty) {
    if (qty == qty.roundToDouble()) return qty.toInt().toString();
    return qty.toStringAsFixed(1);
  }
}
