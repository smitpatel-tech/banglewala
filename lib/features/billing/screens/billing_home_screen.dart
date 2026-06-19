import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../models/invoice_model.dart';
import '../repositories/invoices_repository.dart';

// ── Billing Home Dashboard ────────────────────────────────────────────────────

class BillingHomeScreen extends ConsumerWidget {
  const BillingHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(billingDashboardStatsProvider);
    final recentAsync = ref.watch(_recentInvoicesProvider);
    final fmt = NumberFormat('#,##,##0.00', 'en_IN');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Billing & GST', style: AppTextStyles.headlineSmall),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart_outlined,
                color: AppColors.textPrimary),
            tooltip: 'Outstanding Report',
            onPressed: () => context.push('/billing/outstanding'),
          ),
          IconButton(
            icon: const Icon(Icons.people_outline,
                color: AppColors.textPrimary),
            tooltip: 'Customers',
            onPressed: () => context.push('/billing/customers'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(billingDashboardStatsProvider);
          ref.invalidate(_recentInvoicesProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            // ── Stats cards ────────────────────────────────────────────────
            statsAsync.when(
              loading: () => _StatsLoadingShimmer(),
              error: (e, _) => Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.errorLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text('Stats unavailable: $e',
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.error)),
              ),
              data: (stats) => Column(
                children: [
                  // Outstanding + Pending
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Total Outstanding',
                          value:
                              '₹${fmt.format(stats['total_outstanding'] ?? 0)}',
                          icon: Icons.warning_amber_rounded,
                          color: AppColors.error,
                          badge: '${stats['pending_invoice_count'] ?? 0} invoices',
                          onTap: () => context.push('/billing/outstanding'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Received This Month',
                          value:
                              '₹${fmt.format(stats['received_this_month'] ?? 0)}',
                          icon: Icons.check_circle_outline,
                          color: AppColors.success,
                          badge:
                              '${stats['paid_invoices_this_month'] ?? 0} paid',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Total Invoiced',
                          value:
                              '₹${fmt.format(stats['total_invoiced_all_time'] ?? 0)}',
                          icon: Icons.receipt_long_outlined,
                          color: AppColors.info,
                          badge:
                              '${stats['total_invoice_count'] ?? 0} invoices',
                          onTap: () => context.push('/billing/invoices'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatCard(
                          label: 'Avg. Days to Pay',
                          value:
                              '${stats['avg_days_to_payment']?.toStringAsFixed(1) ?? '—'} days',
                          icon: Icons.schedule_outlined,
                          color: AppColors.warning,
                          badge: 'Collection speed',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ── Quick Actions ──────────────────────────────────────────────
            Text('Quick Actions', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 10),
            Row(
              children: [
                _QuickAction(
                  icon: Icons.add_circle_outline,
                  label: 'Create Invoice',
                  color: AppColors.primary,
                  onTap: () => context.push('/billing/invoices/create'),
                ),
                _QuickAction(
                  icon: Icons.people_outline,
                  label: 'Customers',
                  color: AppColors.info,
                  onTap: () => context.push('/billing/customers'),
                ),
                _QuickAction(
                  icon: Icons.receipt_long_outlined,
                  label: 'All Invoices',
                  color: AppColors.warning,
                  onTap: () => context.push('/billing/invoices'),
                ),
                _QuickAction(
                  icon: Icons.bar_chart_outlined,
                  label: 'Outstanding',
                  color: AppColors.error,
                  onTap: () => context.push('/billing/outstanding'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // ── Recent Invoices ────────────────────────────────────────────
            Row(
              children: [
                Text('Recent Invoices', style: AppTextStyles.headlineSmall),
                const Spacer(),
                TextButton(
                  onPressed: () => context.push('/billing/invoices'),
                  child: const Text('See All'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            recentAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, st) => const SizedBox.shrink(),
              data: (invoices) => invoices.isEmpty
                  ? Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.receipt_outlined,
                              size: 48, color: AppColors.textHint),
                          const SizedBox(height: 8),
                          Text('No invoices yet',
                              style: AppTextStyles.bodyMedium),
                          const SizedBox(height: 4),
                          Text(
                            'Create your first invoice to get started',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.textSecondary),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: invoices
                          .map((inv) => _RecentInvoiceTile(
                              invoice: inv, fmt: fmt))
                          .toList(),
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/billing/invoices/create'),
        icon: const Icon(Icons.add),
        label: const Text('Create Invoice'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
    );
  }
}

// Provider for recent invoices
final _recentInvoicesProvider = FutureProvider<List<InvoiceModel>>((ref) {
  return ref.read(invoicesRepositoryProvider).fetchRecentInvoices(5);
});

// ── Stat Card ────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? badge;
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.badge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
                if (onTap != null) ...[
                  const Spacer(),
                  Icon(Icons.chevron_right,
                      size: 16, color: AppColors.textHint),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(value,
                style: AppTextStyles.headlineSmall
                    .copyWith(color: color),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(label,
                style: AppTextStyles.caption
                    .copyWith(color: AppColors.textSecondary)),
            if (badge != null) ...[
              const SizedBox(height: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(badge!,
                    style: AppTextStyles.caption
                        .copyWith(color: color, fontWeight: FontWeight.bold)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Quick Action ─────────────────────────────────────────────────────────────

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: AppTextStyles.caption
                  .copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Recent Invoice Tile ───────────────────────────────────────────────────────

class _RecentInvoiceTile extends StatelessWidget {
  final InvoiceModel invoice;
  final NumberFormat fmt;

  const _RecentInvoiceTile({required this.invoice, required this.fmt});

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(invoice.paymentStatus);

    return GestureDetector(
      onTap: () => context.push('/billing/invoices/${invoice.id}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                invoice.invoiceNumber,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(invoice.customerName ?? '—',
                      style: AppTextStyles.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(
                    DateFormat('dd MMM yyyy').format(invoice.date),
                    style: AppTextStyles.caption
                        .copyWith(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('₹${fmt.format(invoice.total)}',
                    style: AppTextStyles.bodySmall
                        .copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    invoice.paymentStatus.label.toUpperCase(),
                    style: AppTextStyles.caption
                        .copyWith(color: statusColor, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(PaymentStatus s) {
    switch (s) {
      case PaymentStatus.paid: return AppColors.success;
      case PaymentStatus.partial: return AppColors.warning;
      case PaymentStatus.pending: return AppColors.error;
    }
  }
}

class _StatsLoadingShimmer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.3,
      children: List.generate(
        4,
        (_) => Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
        ),
      ),
    );
  }
}
