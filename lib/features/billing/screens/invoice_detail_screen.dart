import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/business_info.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../settings/providers/business_settings_provider.dart';
import '../models/invoice_model.dart';
import '../models/payment_model.dart';
import '../repositories/invoices_repository.dart';
import '../repositories/payments_repository.dart';
import '../services/invoice_pdf_service.dart';
import '../utils/amount_in_words.dart';

// ── Invoice Detail Screen ────────────────────────────────────────────────────

class InvoiceDetailScreen extends ConsumerWidget {
  final String invoiceId;
  const InvoiceDetailScreen({super.key, required this.invoiceId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoiceAsync = ref.watch(invoiceDetailProvider(invoiceId));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Invoice Details', style: AppTextStyles.headlineSmall),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
        actions: invoiceAsync.value != null
            ? [
                IconButton(
                  icon: const Icon(Icons.share_outlined, color: AppColors.textPrimary),
                  tooltip: 'View & Share PDF',
                  onPressed: () => _previewAndShare(context, ref, invoiceAsync.value!),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: AppColors.error),
                  onPressed: () =>
                      _deleteInvoice(context, ref, invoiceAsync.value!),
                ),
              ]
            : null,
      ),
      body: invoiceAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.error, size: 48),
              const SizedBox(height: 12),
              Text('Error loading invoice',
                  style: AppTextStyles.bodyMedium),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => ref.invalidate(invoiceDetailProvider(invoiceId)),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (invoice) => _InvoiceDetailBody(invoice: invoice),
      ),
    );
  }

  BusinessInfo _getBusinessInfo(WidgetRef ref) {
    return ref.read(businessInfoProvider);
  }

  /// Opens a full PDF preview. From the preview the user can print or share.
  Future<void> _previewAndShare(BuildContext context, WidgetRef ref, InvoiceModel invoice) async {
    try {
      final info = _getBusinessInfo(ref);
      await InvoicePdfService.previewInvoice(invoice: invoice, businessInfo: info);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF error: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _deleteInvoice(
      BuildContext context, WidgetRef ref, InvoiceModel invoice) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Invoice?',
      message:
          'This will permanently delete invoice ${invoice.invoiceNumber} and all its payments.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await ref.read(invoicesProvider.notifier).deleteInvoice(invoice.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invoice deleted'),
          backgroundColor: AppColors.success,
        ),
      );
      context.pop();
    }
  }
}

class _InvoiceDetailBody extends ConsumerStatefulWidget {
  final InvoiceModel invoice;
  const _InvoiceDetailBody({required this.invoice});

  @override
  ConsumerState<_InvoiceDetailBody> createState() =>
      _InvoiceDetailBodyState();
}

class _InvoiceDetailBodyState extends ConsumerState<_InvoiceDetailBody> {
  bool _showRecordPayment = false;

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');
    final dateFmt = DateFormat('dd MMM yyyy');

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Invoice header card ──────────────────────────────────────────
          _InvoiceHeaderCard(invoice: invoice, fmt: fmt, dateFmt: dateFmt),
          const SizedBox(height: 14),

          // ── Line items table ────────────────────────────────────────────
          _ItemsTable(invoice: invoice, fmt: fmt),
          const SizedBox(height: 14),

          // ── Tax summary ─────────────────────────────────────────────────
          _TaxSummaryCard(invoice: invoice, fmt: fmt),
          const SizedBox(height: 14),

          // ── Payment status card ─────────────────────────────────────────
          _PaymentStatusCard(
            invoice: invoice,
            fmt: fmt,
            onRecordPayment: () =>
                setState(() => _showRecordPayment = !_showRecordPayment),
          ),

          // ── Record payment form (inline) ────────────────────────────────
          if (_showRecordPayment) ...[
            const SizedBox(height: 14),
            RecordPaymentSheet(
              invoice: invoice,
              onRecorded: () {
                setState(() => _showRecordPayment = false);
                ref.invalidate(invoiceDetailProvider(invoice.id));
                ref.invalidate(invoicesProvider);
                ref.invalidate(billingDashboardStatsProvider);
              },
            ),
          ],

          const SizedBox(height: 14),

          // ── Payments list ───────────────────────────────────────────────
          if (invoice.payments.isNotEmpty)
            _PaymentsListCard(
              invoice: invoice,
              fmt: fmt,
              dateFmt: dateFmt,
              onDeleted: () {
                ref.invalidate(invoiceDetailProvider(invoice.id));
                ref.invalidate(invoicesProvider);
              },
            ),
        ],
      ),
    );
  }
}

// ── Header Card ──────────────────────────────────────────────────────────────

class _InvoiceHeaderCard extends StatelessWidget {
  final InvoiceModel invoice;
  final NumberFormat fmt;
  final DateFormat dateFmt;

  const _InvoiceHeaderCard(
      {required this.invoice, required this.fmt, required this.dateFmt});

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(invoice.paymentStatus);
    final statusLabel = invoice.paymentStatus.label.toUpperCase();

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      invoice.invoiceNumber,
                      style: AppTextStyles.headlineSmall.copyWith(
                        color: AppColors.primary,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(invoice.customerName ?? '—',
                        style: AppTextStyles.bodyMediumMedium),
                    if (invoice.customerAddress != null)
                      Text(invoice.customerAddress!,
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.textSecondary)),
                    if (invoice.customerGstin != null)
                      Text('GSTIN: ${invoice.customerGstin}',
                          style: AppTextStyles.caption),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Text(statusLabel,
                    style: AppTextStyles.caption
                        .copyWith(color: statusColor, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _infoCell('Date', dateFmt.format(invoice.date)),
              _infoCell('GST Type',
                  invoice.isInterstate ? 'IGST (Interstate)' : 'CGST+SGST'),
              _infoCell('Total', '₹${fmt.format(invoice.total)}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoCell(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(value, style: AppTextStyles.bodySmall),
        ],
      );

  Color _statusColor(PaymentStatus s) {
    switch (s) {
      case PaymentStatus.paid:
        return AppColors.success;
      case PaymentStatus.partial:
        return AppColors.warning;
      case PaymentStatus.pending:
        return AppColors.error;
    }
  }
}

// ── Items Table ───────────────────────────────────────────────────────────────

class _ItemsTable extends StatelessWidget {
  final InvoiceModel invoice;
  final NumberFormat fmt;
  const _ItemsTable({required this.invoice, required this.fmt});

  @override
  Widget build(BuildContext context) {
    if (invoice.items.isEmpty) return const SizedBox.shrink();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Text('Items', style: AppTextStyles.headlineSmall),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Table(
              defaultColumnWidth: const IntrinsicColumnWidth(),
              border: TableBorder.all(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(8),
              ),
              children: [
                // Header
                TableRow(
                  decoration:
                      const BoxDecoration(color: AppColors.surfaceVariant),
                  children: ['#', 'Description', 'HSN', 'Size', 'Qty', 'Unit',
                          'Rate', 'Taxable', 'GST', 'Total']
                      .map((h) => _th(h))
                      .toList(),
                ),
                // Data rows
                ...invoice.items.asMap().entries.map((e) {
                  final item = e.value;
                  return TableRow(children: [
                    _td('${e.key + 1}'),
                    _td(item.description, alignLeft: true),
                    _td(item.hsnCode),
                    _td(item.size ?? '—'),
                    _td(item.quantity.toString()),
                    _td(item.unit),
                    _td('₹${fmt.format(item.rate)}'),
                    _td('₹${fmt.format(item.taxableAmount)}'),
                    _td('₹${fmt.format(item.gstAmount)}'),
                    _td('₹${fmt.format(item.total)}', bold: true),
                  ]);
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _th(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(text,
            style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.bold)),
      );

  Widget _td(String text, {bool alignLeft = false, bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(
          text,
          style: AppTextStyles.caption.copyWith(
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
          textAlign: alignLeft ? TextAlign.left : TextAlign.center,
        ),
      );
}

// ── Tax Summary Card ─────────────────────────────────────────────────────────

class _TaxSummaryCard extends StatelessWidget {
  final InvoiceModel invoice;
  final NumberFormat fmt;
  const _TaxSummaryCard({required this.invoice, required this.fmt});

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
          Text('Tax Summary', style: AppTextStyles.headlineSmall),
          const SizedBox(height: 12),
          _row('Items Subtotal', '₹${fmt.format(invoice.subtotal + invoice.discount)}'),
          if (invoice.discount > 0)
            _row('Discount', '- ₹${fmt.format(invoice.discount)}',
                color: AppColors.success),
          _row('Taxable Value', '₹${fmt.format(invoice.subtotal)}'),
          if (!invoice.isInterstate) ...[
            _row('CGST @ 1.5%', '₹${fmt.format(invoice.cgstAmount)}'),
            _row('SGST @ 1.5%', '₹${fmt.format(invoice.sgstAmount)}'),
          ] else
            _row('IGST @ 3%', '₹${fmt.format(invoice.igstAmount)}'),
          const Divider(height: 20),
          _row('Grand Total', '₹${fmt.format(invoice.total)}',
              bold: true, color: AppColors.primary),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Amount in words: ${AmountInWords.convert(invoice.total)}',
              style: AppTextStyles.caption
                  .copyWith(fontStyle: FontStyle.italic),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value,
      {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodySmall.copyWith(
              color: color ?? AppColors.textSecondary,
              fontWeight:
                  bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodySmall.copyWith(
              color: color ?? AppColors.textPrimary,
              fontWeight:
                  bold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Payment Status Card ───────────────────────────────────────────────────────

class _PaymentStatusCard extends StatelessWidget {
  final InvoiceModel invoice;
  final NumberFormat fmt;
  final VoidCallback onRecordPayment;

  const _PaymentStatusCard({
    required this.invoice,
    required this.fmt,
    required this.onRecordPayment,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = invoice.paymentStatus == PaymentStatus.paid;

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
          Text('Payment', style: AppTextStyles.headlineSmall),
          const SizedBox(height: 12),
          Row(
            children: [
              _paymentBox('Invoiced', invoice.total, AppColors.info, fmt),
              const SizedBox(width: 10),
              _paymentBox('Paid', invoice.amountPaid, AppColors.success, fmt),
              const SizedBox(width: 10),
              _paymentBox('Balance',
                  invoice.balanceDue, AppColors.error, fmt),
            ],
          ),
          if (!isPaid) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: const Text('Record Payment'),
                onPressed: onRecordPayment,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: const BorderSide(color: AppColors.primary),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentBox(String label, double amount, Color color, NumberFormat fmt) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style:
                    AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text(
              '₹${fmt.format(amount)}',
              style: AppTextStyles.bodySmall
                  .copyWith(color: color, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Payments List Card ────────────────────────────────────────────────────────

class _PaymentsListCard extends ConsumerWidget {
  final InvoiceModel invoice;
  final NumberFormat fmt;
  final DateFormat dateFmt;
  final VoidCallback onDeleted;

  const _PaymentsListCard({
    required this.invoice,
    required this.fmt,
    required this.dateFmt,
    required this.onDeleted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
          Text('Payment History', style: AppTextStyles.headlineSmall),
          const SizedBox(height: 10),
          ...invoice.payments.map((p) => _paymentTile(context, ref, p)),
        ],
      ),
    );
  }

  Widget _paymentTile(
      BuildContext context, WidgetRef ref, PaymentModel payment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.successLight,
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.success,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Icon(
                payment.paymentMode.icon,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(payment.paymentMode.label,
                    style: AppTextStyles.bodySmall),
                if (payment.reference != null)
                  Text('Ref: ${payment.reference}',
                      style: AppTextStyles.caption
                          .copyWith(color: AppColors.textSecondary)),
                Text(dateFmt.format(payment.date),
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary)),
              ],
            ),
          ),
          Text(
            '₹${fmt.format(payment.amount)}',
            style: AppTextStyles.bodyMediumMedium
                .copyWith(color: AppColors.success),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.delete_outline,
                size: 18, color: AppColors.error),
            onPressed: () async {
              final confirmed = await showConfirmDialog(
                context,
                title: 'Delete Payment?',
                message: 'This will remove ₹${fmt.format(payment.amount)} from recorded payments.',
                confirmLabel: 'Delete',
                isDestructive: true,
              );
              if (confirmed) {
                await ref
                    .read(paymentsProvider.notifier)
                    .deletePayment(payment.id!);
                onDeleted();
              }
            },
          ),
        ],
      ),
    );
  }
}

// ── Record Payment Form (Inline) ──────────────────────────────────────────────

class RecordPaymentSheet extends ConsumerStatefulWidget {
  final InvoiceModel invoice;
  final VoidCallback onRecorded;

  const RecordPaymentSheet({
    super.key,
    required this.invoice,
    required this.onRecorded,
  });

  @override
  ConsumerState<RecordPaymentSheet> createState() =>
      _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends ConsumerState<RecordPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountCtrl;
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  DateTime _date = DateTime.now();
  PaymentMode _mode = PaymentMode.cash;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
        text: widget.invoice.balanceDue.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await ref.read(paymentsProvider.notifier).recordPayment({
        'invoice_id': widget.invoice.id,
        'amount': double.parse(_amountCtrl.text),
        'date': _date.toIso8601String().substring(0, 10),
        'mode': _mode.name,
        'payment_mode': _mode.name,
        'reference': _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
        'notes': _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment recorded successfully'),
            backgroundColor: AppColors.success,
          ),
        );
        widget.onRecorded();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(formatNetworkError(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxAmount = widget.invoice.balanceDue;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Record Payment', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 14),
            // Amount
            TextFormField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Amount (₹) *',
                prefixText: '₹ ',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final amt = double.tryParse(v ?? '');
                if (amt == null || amt <= 0) {
                  return 'Enter a valid amount';
                }
                if (amt > maxAmount) {
                  return 'Cannot exceed balance ₹${maxAmount.toStringAsFixed(2)}';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            // Date
            InkWell(
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                );
                if (d != null) setState(() => _date = d);
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today,
                        size: 18, color: AppColors.textSecondary),
                    const SizedBox(width: 10),
                    Text(DateFormat('dd MMM yyyy').format(_date),
                        style: AppTextStyles.bodyMedium),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Payment mode chips
            Wrap(
              spacing: 8,
              children: PaymentMode.values.map((m) {
                final selected = m == _mode;
                return ChoiceChip(
                  avatar: Icon(
                    m.icon,
                    size: 16,
                    color: selected ? AppColors.primary : AppColors.textSecondary,
                  ),
                  label: Text(m.label),
                  selected: selected,
                  onSelected: (_) => setState(() => _mode = m),
                  selectedColor: AppColors.primaryContainer,
                  labelStyle: AppTextStyles.caption.copyWith(
                    color: selected ? AppColors.primary : AppColors.textPrimary,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _refCtrl,
              decoration: const InputDecoration(
                labelText: 'Reference / UTR (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.success,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Text('Save Payment',
                        style: AppTextStyles.bodyMediumMedium
                            .copyWith(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
