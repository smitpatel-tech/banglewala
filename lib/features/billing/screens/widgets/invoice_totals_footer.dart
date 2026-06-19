import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../utils/gst_calculator.dart';

/// Sticky bottom sheet: GST breakdown rows + Grand Total + Submit button.
class InvoiceTotalsFooter extends StatefulWidget {
  final GstBreakdown breakdown;
  final bool isSubmitting;
  final VoidCallback onSubmit;
  final double discount;
  final ValueChanged<double> onDiscountChanged;

  const InvoiceTotalsFooter({
    super.key,
    required this.breakdown,
    required this.isSubmitting,
    required this.onSubmit,
    required this.discount,
    required this.onDiscountChanged,
  });

  @override
  State<InvoiceTotalsFooter> createState() => _InvoiceTotalsFooterState();
}

class _InvoiceTotalsFooterState extends State<InvoiceTotalsFooter> {
  late final TextEditingController _discountCtrl;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _discountCtrl = TextEditingController(
      text: widget.discount > 0 ? widget.discount.toStringAsFixed(2) : '',
    );
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');
    final breakdown = widget.breakdown;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, -4),
          )
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Expandable breakdown
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Price Breakdown',
                    style: AppTextStyles.bodySmall
                        .copyWith(color: AppColors.textSecondary)),
                Icon(
                  _expanded
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_up,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 8),
            _row('Items Subtotal', '₹${fmt.format(breakdown.subtotal)}'),
            // Discount row
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Text('Discount (₹)',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 32,
                      child: TextField(
                        controller: _discountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,2}')),
                        ],
                        textAlign: TextAlign.right,
                        style: AppTextStyles.bodySmall,
                        decoration: InputDecoration(
                          hintText: '0.00',
                          hintStyle: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.textHint),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 6),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide:
                                BorderSide(color: AppColors.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                            borderSide:
                                BorderSide(color: AppColors.primary),
                          ),
                        ),
                        onChanged: (v) {
                          final val = double.tryParse(v) ?? 0.0;
                          widget.onDiscountChanged(val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (breakdown.discount > 0)
              _row('After Discount',
                  '₹${fmt.format(breakdown.taxableValue)}',
                  color: AppColors.success),
            if (!breakdown.isInterstate) ...[
              _row('CGST (1.5%)', '₹${fmt.format(breakdown.cgst)}'),
              _row('SGST (1.5%)', '₹${fmt.format(breakdown.sgst)}'),
            ] else
              _row('IGST (3%)', '₹${fmt.format(breakdown.igst)}'),
            const SizedBox(height: 4),
          ],
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Grand Total', style: AppTextStyles.headlineSmall),
              Text(
                '₹${fmt.format(breakdown.grandTotal)}',
                style: AppTextStyles.headlineSmall
                    .copyWith(color: AppColors.primary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: widget.isSubmitting ? null : widget.onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: widget.isSubmitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Create Invoice',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary)),
          Text(value,
              style: AppTextStyles.bodySmall
                  .copyWith(color: color)),
        ],
      ),
    );
  }
}
