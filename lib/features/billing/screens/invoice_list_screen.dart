import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../models/invoice_model.dart';

// Provider imports (will be available once providers are created)
import '../repositories/invoices_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Filter & Sort enums
// ─────────────────────────────────────────────────────────────────────────────
enum _InvoiceFilter {
  all,
  pending,
  partial,
  paid,
  thisMonth,
  overdue;

  String get label {
    switch (this) {
      case _InvoiceFilter.all:
        return 'All';
      case _InvoiceFilter.pending:
        return 'Pending';
      case _InvoiceFilter.partial:
        return 'Partial';
      case _InvoiceFilter.paid:
        return 'Paid';
      case _InvoiceFilter.thisMonth:
        return 'This Month';
      case _InvoiceFilter.overdue:
        return 'Overdue';
    }
  }
}

enum _InvoiceSort {
  newestFirst,
  oldestFirst,
  amountHigh,
  amountLow,
  outstandingHigh;

  String get label {
    switch (this) {
      case _InvoiceSort.newestFirst:
        return 'Newest First';
      case _InvoiceSort.oldestFirst:
        return 'Oldest First';
      case _InvoiceSort.amountHigh:
        return 'Amount (High to Low)';
      case _InvoiceSort.amountLow:
        return 'Amount (Low to High)';
      case _InvoiceSort.outstandingHigh:
        return 'Outstanding (High)';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class InvoiceListScreen extends ConsumerStatefulWidget {
  const InvoiceListScreen({super.key});

  @override
  ConsumerState<InvoiceListScreen> createState() => _InvoiceListScreenState();
}

class _InvoiceListScreenState extends ConsumerState<InvoiceListScreen> {
  final _searchController = TextEditingController();
  bool _searchExpanded = false;
  String _searchQuery = '';
  _InvoiceFilter _activeFilter = _InvoiceFilter.all;
  _InvoiceSort _activeSort = _InvoiceSort.newestFirst;

  static final _currencyFormat = NumberFormat('#,##,##0.##', 'en_IN');
  static final _dateFormat = DateFormat('d MMM yyyy');

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Filter + sort logic
  // ---------------------------------------------------------------------------
  List<InvoiceModel> _applyFiltersAndSort(List<InvoiceModel> all) {
    List<InvoiceModel> list = all;

    // Search
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((inv) {
        final numMatch = inv.invoiceNumber.toLowerCase().contains(q);
        final custMatch =
            inv.customerName?.toLowerCase().contains(q) ?? false;
        return numMatch || custMatch;
      }).toList();
    }

    // Filter
    final now = DateTime.now();
    switch (_activeFilter) {
      case _InvoiceFilter.all:
        break;
      case _InvoiceFilter.pending:
        list = list
            .where((i) => i.paymentStatus == PaymentStatus.pending)
            .toList();
      case _InvoiceFilter.partial:
        list = list
            .where((i) => i.paymentStatus == PaymentStatus.partial)
            .toList();
      case _InvoiceFilter.paid:
        list = list
            .where((i) => i.paymentStatus == PaymentStatus.paid)
            .toList();
      case _InvoiceFilter.thisMonth:
        list = list.where((i) {
          return i.date.year == now.year && i.date.month == now.month;
        }).toList();
      case _InvoiceFilter.overdue:
        list = list.where((i) {
          final isUnpaid = i.paymentStatus != PaymentStatus.paid;
          final isOld = i.date.difference(now).inDays < -30;
          return isUnpaid && isOld;
        }).toList();
    }

    // Sort
    list = List<InvoiceModel>.from(list);
    switch (_activeSort) {
      case _InvoiceSort.newestFirst:
        list.sort((a, b) => b.date.compareTo(a.date));
      case _InvoiceSort.oldestFirst:
        list.sort((a, b) => a.date.compareTo(b.date));
      case _InvoiceSort.amountHigh:
        list.sort((a, b) => b.total.compareTo(a.total));
      case _InvoiceSort.amountLow:
        list.sort((a, b) => a.total.compareTo(b.total));
      case _InvoiceSort.outstandingHigh:
        list.sort((a, b) => b.balanceDue.compareTo(a.balanceDue));
    }

    return list;
  }

  // ---------------------------------------------------------------------------
  // Sort bottom sheet
  // ---------------------------------------------------------------------------
  void _showSortBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('Sort By', style: AppTextStyles.headlineSmall),
              const SizedBox(height: 12),
              RadioGroup<_InvoiceSort>(
                groupValue: _activeSort,
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _activeSort = v);
                  setSheetState(() {});
                  Navigator.of(ctx).pop();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _InvoiceSort.values.map(
                    (sort) => RadioListTile<_InvoiceSort>(
                      value: sort,
                      title: Text(sort.label, style: AppTextStyles.bodyMedium),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Delete invoice
  // ---------------------------------------------------------------------------
  Future<void> _deleteInvoice(InvoiceModel invoice) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Invoice?',
      message:
          'Deleting "${invoice.invoiceNumber}" will permanently remove the invoice and all associated payment records.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await ref
          .read(invoicesProvider.notifier)
          .deleteInvoice(invoice.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Invoice ${invoice.invoiceNumber} deleted successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete invoice: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Status badge helpers
  // ---------------------------------------------------------------------------
  Color _statusColor(PaymentStatus status) {
    switch (status) {
      case PaymentStatus.paid:
        return AppColors.success;
      case PaymentStatus.partial:
        return AppColors.warning;
      case PaymentStatus.pending:
        return AppColors.neutralIndicator;
    }
  }

  Widget _buildStatusRow(InvoiceModel invoice) {
    final color = _statusColor(invoice.paymentStatus);
    String statusText;

    switch (invoice.paymentStatus) {
      case PaymentStatus.paid:
        statusText = '✓ PAID — ₹${_currencyFormat.format(invoice.total)}';
      case PaymentStatus.partial:
        statusText =
            'PARTIAL — ₹${_currencyFormat.format(invoice.amountPaid)} paid · ₹${_currencyFormat.format(invoice.balanceDue)} due';
      case PaymentStatus.pending:
        statusText =
            'PENDING — ₹${_currencyFormat.format(invoice.balanceDue)} due';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        statusText,
        style: AppTextStyles.badge.copyWith(color: color),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Invoice card
  // ---------------------------------------------------------------------------
  Widget _buildInvoiceCard(InvoiceModel invoice) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/billing/invoices/${invoice.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Invoice number + menu
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      invoice.invoiceNumber,
                      style: AppTextStyles.cardTitle.copyWith(
                        color: AppColors.primary,
                        fontFamily: 'monospace',
                        fontSize: 13,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  _buildInvoicePopupMenu(invoice),
                ],
              ),

              // Customer name
              if (invoice.customerName?.isNotEmpty == true) ...[
                const SizedBox(height: 2),
                Text(
                  invoice.customerName!,
                  style: AppTextStyles.metadata,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],

              const SizedBox(height: 8),

              // Row 2: date + total
              Row(
                children: [
                  Text(
                    _dateFormat.format(invoice.date),
                    style: AppTextStyles.caption,
                  ),
                  const Spacer(),
                  Text(
                    '₹${_currencyFormat.format(invoice.total)}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // Status row
              _buildStatusRow(invoice),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInvoicePopupMenu(InvoiceModel invoice) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert,
          size: 20, color: AppColors.textSecondary),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (value) {
        switch (value) {
          case 'view':
            context.push('/billing/invoices/${invoice.id}');
          case 'payment':
            context.push('/billing/invoices/${invoice.id}/payment');
          case 'delete':
            _deleteInvoice(invoice);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'view',
          child: Row(
            children: [
              Icon(Icons.visibility_outlined,
                  size: 18, color: AppColors.textSecondary),
              SizedBox(width: 10),
              Text('View Details'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'payment',
          child: Row(
            children: [
              Icon(Icons.payments_outlined,
                  size: 18, color: AppColors.textSecondary),
              SizedBox(width: 10),
              Text('Record Payment'),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Icons.delete_outline,
                  size: 18, color: AppColors.error),
              const SizedBox(width: 10),
              Text('Delete',
                  style: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.error)),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Search bar
  // ---------------------------------------------------------------------------
  Widget _buildSearchBar() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      height: _searchExpanded ? 58 : 0,
      color: AppColors.surface,
      child: _searchExpanded
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextFormField(
                controller: _searchController,
                autofocus: true,
                style: AppTextStyles.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Search by invoice # or customer...',
                  hintStyle: AppTextStyles.bodyMedium
                      .copyWith(color: AppColors.textHint),
                  prefixIcon: const Icon(Icons.search,
                      size: 20, color: AppColors.textSecondary),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear,
                              size: 18, color: AppColors.textSecondary),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.surfaceVariant,
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildFilterPills() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _InvoiceFilter.values.map((filter) {
            final isActive = filter == _activeFilter;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _activeFilter = filter),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppColors.primary
                        : AppColors.surfaceVariant,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    filter.label,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: isActive
                          ? AppColors.textOnPrimary
                          : AppColors.textSecondary,
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Main build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final invoicesAsync = ref.watch(invoicesProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Invoices', style: AppTextStyles.headlineSmall),
        actions: [
          IconButton(
            icon: Icon(
              _searchExpanded ? Icons.search_off : Icons.search,
              color: AppColors.textSecondary,
            ),
            onPressed: () {
              setState(() {
                _searchExpanded = !_searchExpanded;
                if (!_searchExpanded) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.sort_rounded,
                color: AppColors.textSecondary),
            onPressed: _showSortBottomSheet,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(
              (_searchExpanded ? 58 : 0) + 46),
          child: Column(
            children: [
              _buildSearchBar(),
              _buildFilterPills(),
            ],
          ),
        ),
      ),
      body: invoicesAsync.when(
        loading: () => const ShimmerLoading(),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline,
                    size: 48, color: AppColors.error),
                const SizedBox(height: 12),
                Text('Failed to load invoices',
                    style: AppTextStyles.sectionTitle),
                const SizedBox(height: 6),
                Text(err.toString(),
                    style: AppTextStyles.metadata,
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(invoicesProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (allInvoices) {
          final invoices = _applyFiltersAndSort(allInvoices);

          if (invoices.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.receipt_long_outlined,
              title: allInvoices.isEmpty
                  ? 'No invoices yet'
                  : 'No matching invoices',
              subtitle: allInvoices.isEmpty
                  ? 'Create your first GST invoice'
                  : 'Try adjusting your search or filter',
              actionLabel:
                  allInvoices.isEmpty ? 'Create Invoice' : null,
              onAction: allInvoices.isEmpty
                  ? () => context.push('/billing/invoices/create')
                  : null,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 100),
            itemCount: invoices.length,
            itemBuilder: (_, i) => _buildInvoiceCard(invoices[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/billing/invoices/create'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        icon: const Icon(Icons.add),
        label: const Text('Create Invoice'),
      ),
    );
  }
}
