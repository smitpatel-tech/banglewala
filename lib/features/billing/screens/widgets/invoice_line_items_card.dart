import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../models/invoice_item_model.dart';
import '../../providers/create_invoice_provider.dart';

/// The "Items" card: Add/From Stock buttons, empty state, and a row per item.
///
/// Does NOT know about stock picking — that is handled by the parent screen
/// which calls [onOpenStockPicker].
class InvoiceLineItemsCard extends StatelessWidget {
  final CreateInvoiceState state;
  final VoidCallback onAddItem;
  final VoidCallback onOpenStockPicker;
  final void Function(int index, InvoiceItemModel updated) onUpdateItem;
  final void Function(int index) onRemoveItem;

  const InvoiceLineItemsCard({
    super.key,
    required this.state,
    required this.onAddItem,
    required this.onOpenStockPicker,
    required this.onUpdateItem,
    required this.onRemoveItem,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card header with action buttons
          Row(
            children: [
              Text('Items', style: AppTextStyles.headlineSmall),
              const Spacer(),
              OutlinedButton.icon(
                icon: const Icon(Icons.inventory_2_outlined, size: 15),
                label: const Text('From Stock'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: onOpenStockPicker,
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Item'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(fontSize: 12),
                ),
                onPressed: onAddItem,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Body
          state.items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 40,
                            color: AppColors.textHint
                                .withValues(alpha: 0.5)),
                        const SizedBox(height: 8),
                        Text(
                          'No items yet',
                          style: AppTextStyles.bodyMediumMedium.copyWith(
                              color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tap "Add Item" to enter manually\nor "From Stock" to pick from inventory',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textHint),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: state.items.asMap().entries.map((entry) {
                    return InvoiceLineItemRow(
                      index: entry.key,
                      item: entry.value,
                      onUpdate: (updated) =>
                          onUpdateItem(entry.key, updated),
                      onRemove: () => onRemoveItem(entry.key),
                    );
                  }).toList(),
                ),
        ],
      ),
    );
  }
}

/// A single editable line-item row (description, size, unit, qty, rate, total).
class InvoiceLineItemRow extends StatefulWidget {
  final int index;
  final InvoiceItemModel item;
  final ValueChanged<InvoiceItemModel> onUpdate;
  final VoidCallback onRemove;

  const InvoiceLineItemRow({
    super.key,
    required this.index,
    required this.item,
    required this.onUpdate,
    required this.onRemove,
  });

  @override
  State<InvoiceLineItemRow> createState() => _InvoiceLineItemRowState();
}

class _InvoiceLineItemRowState extends State<InvoiceLineItemRow> {
  late TextEditingController _descCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _rateCtrl;
  String _unit = 'Box';
  String? _size;
  final _sizes = ['', '2/2', '2/4', '2/6', '2/8', '2/10'];
  final _units = ['Box', 'Loose', 'Jodi', 'Other'];

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.item.description);
    _qtyCtrl = TextEditingController(
        text:
            widget.item.quantity > 0 ? widget.item.quantity.toString() : '');
    _rateCtrl = TextEditingController(
        text: widget.item.rate > 0 ? widget.item.rate.toString() : '');
    _unit = widget.item.unit;
    _size = widget.item.size;
  }

  @override
  void didUpdateWidget(InvoiceLineItemRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Sync if externally updated (e.g. stock picker populated description)
    if (widget.item.description != oldWidget.item.description &&
        _descCtrl.text != widget.item.description) {
      _descCtrl.text = widget.item.description;
    }
    if (widget.item.quantity != oldWidget.item.quantity &&
        widget.item.quantity > 0) {
      final txt = widget.item.quantity.toString();
      if (_qtyCtrl.text != txt) _qtyCtrl.text = txt;
    }
    if (widget.item.unit != oldWidget.item.unit) _unit = widget.item.unit;
    if (widget.item.size != oldWidget.item.size) _size = widget.item.size;
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  void _notify() {
    final qty = double.tryParse(_qtyCtrl.text) ?? 0;
    final rate = double.tryParse(_rateCtrl.text) ?? 0;
    widget.onUpdate(widget.item.copyWith(
      description: _descCtrl.text,
      quantity: qty,
      rate: rate,
      unit: _unit,
      size: _size?.isEmpty == true ? null : _size,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');
    final total = (double.tryParse(_qtyCtrl.text) ?? 0) *
        (double.tryParse(_rateCtrl.text) ?? 0); // Excl. GST

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Item ${widget.index + 1}',
                  style: AppTextStyles.caption
                      .copyWith(color: AppColors.primary)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close,
                    size: 18, color: AppColors.error),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: widget.onRemove,
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _descCtrl,
            decoration: const InputDecoration(
              hintText: 'Description *',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => _notify(),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: widget.item.designId != null
                    // Stock item — size is fixed, show read-only
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 13),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(4),
                          color: AppColors.surfaceVariant,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Size',
                                style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: 11)),
                            const SizedBox(height: 2),
                            Text(_size?.isEmpty == true || _size == null ? '—' : _size!,
                                style: AppTextStyles.bodySmall),
                          ],
                        ),
                      )
                    // Manual item — size is editable
                    : DropdownButtonFormField<String>(
                        initialValue: _size ?? '',
                        decoration: const InputDecoration(
                          labelText: 'Size',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: _sizes
                            .map((s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s.isEmpty ? '—' : s),
                                ))
                            .toList(),
                        onChanged: (v) {
                          setState(() => _size = v);
                          _notify();
                        },
                      ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: widget.item.designId != null
                    // Stock item — unit is fixed from packaging type, show read-only
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 13),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(4),
                          color: AppColors.surfaceVariant,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Unit',
                                style: AppTextStyles.caption.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: 11)),
                            const SizedBox(height: 2),
                            Text(_unit, style: AppTextStyles.bodySmall),
                          ],
                        ),
                      )
                    // Manual item — unit is selectable
                    : DropdownButtonFormField<String>(
                        initialValue: _units.contains(_unit) ? _unit : _units.first,
                        decoration: const InputDecoration(
                          labelText: 'Unit',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                        items: _units
                            .map((u) =>
                                DropdownMenuItem(value: u, child: Text(u)))
                            .toList(),
                        onChanged: (v) {
                          setState(() => _unit = v ?? _units.first);
                          _notify();
                        },
                      ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qtyCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Qty *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d*'))
                  ],
                  onChanged: (_) => _notify(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _rateCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Rate (₹) *',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*\.?\d*'))
                  ],
                  onChanged: (_) => _notify(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 13),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total',
                          style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary)),
                      Text(
                        '₹${fmt.format(total)}',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
