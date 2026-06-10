import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../models/customer_model.dart';

// Provider imports (will be available once providers are created)
import '../repositories/customers_repository.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Filter options
// ─────────────────────────────────────────────────────────────────────────────
enum _CustomerFilter {
  all,
  withOutstanding,
  gstRegistered,
  recentlyAdded;

  String get label {
    switch (this) {
      case _CustomerFilter.all:
        return 'All';
      case _CustomerFilter.withOutstanding:
        return 'With Outstanding';
      case _CustomerFilter.gstRegistered:
        return 'GST Registered';
      case _CustomerFilter.recentlyAdded:
        return 'Recently Added';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────
class CustomerListScreen extends ConsumerStatefulWidget {
  const CustomerListScreen({super.key});

  @override
  ConsumerState<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends ConsumerState<CustomerListScreen> {
  final _searchController = TextEditingController();
  bool _searchExpanded = false;
  String _searchQuery = '';
  _CustomerFilter _activeFilter = _CustomerFilter.all;

  static final _currencyFormat = NumberFormat('#,##,##0.##', 'en_IN');
  static final _dateFormat = DateFormat('d MMM yyyy');

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Filter + search logic (pure)
  // ---------------------------------------------------------------------------
  List<CustomerModel> _applyFilters(List<CustomerModel> all) {
    List<CustomerModel> list = all;

    // Search
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((c) {
        final nameMatch = c.businessName.toLowerCase().contains(q);
        final gstinMatch = c.gstin?.toLowerCase().contains(q) ?? false;
        return nameMatch || gstinMatch;
      }).toList();
    }

    // Filter pill
    switch (_activeFilter) {
      case _CustomerFilter.all:
        break;
      case _CustomerFilter.withOutstanding:
        list = list
            .where((c) => (c.outstandingBalance ?? 0) > 0)
            .toList();
      case _CustomerFilter.gstRegistered:
        list = list.where((c) => c.isGstRegistered).toList();
      case _CustomerFilter.recentlyAdded:
        final cutoff = DateTime.now().subtract(const Duration(days: 30));
        list = list
            .where((c) => c.createdAt != null && c.createdAt!.isAfter(cutoff))
            .toList();
    }
    return list;
  }

  // ---------------------------------------------------------------------------
  // Delete handler
  // ---------------------------------------------------------------------------
  Future<void> _deleteCustomer(CustomerModel customer) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete Customer?',
      message:
          'Deleting "${customer.businessName}" will permanently remove this customer and all associated data.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await ref.read(customersProvider.notifier).deleteCustomer(customer.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '"${customer.businessName}" deleted successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete customer: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Build helpers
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
                  hintText: 'Search by name or GSTIN...',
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
          children: _CustomerFilter.values.map((filter) {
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
                      fontWeight: isActive
                          ? FontWeight.w600
                          : FontWeight.w500,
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

  Widget _buildCustomerCard(CustomerModel customer) {
    final outstanding = customer.outstandingBalance ?? 0;
    final outstandingColor =
        outstanding > 0 ? AppColors.error : AppColors.success;
    final outstandingText = outstanding > 0
        ? '₹${_currencyFormat.format(outstanding)}'
        : '₹0';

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
        onTap: () => context.push('/billing/customers/edit', extra: customer),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: name + menu
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer.businessName,
                          style: AppTextStyles.cardTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (customer.city != null ||
                            customer.state.isNotEmpty)
                          Text(
                            [
                              if (customer.city?.isNotEmpty == true)
                                customer.city!,
                              if (customer.state.isNotEmpty) customer.state,
                            ].join(', '),
                            style: AppTextStyles.metadata,
                          ),
                      ],
                    ),
                  ),
                  _buildPopupMenu(customer),
                ],
              ),

              // GSTIN row
              if (customer.isGstRegistered &&
                  customer.gstin?.isNotEmpty == true) ...[
                const SizedBox(height: 4),
                Text(
                  customer.gstin!,
                  style: AppTextStyles.caption.copyWith(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
              ],

              const SizedBox(height: 8),

              // Row 3: Outstanding + Last Invoice
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text('Outstanding: ',
                            style: AppTextStyles.labelSmall),
                        Text(
                          outstandingText,
                          style: AppTextStyles.labelSmall.copyWith(
                            color: outstandingColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (customer.lastInvoiceDate != null)
                    Text(
                      'Last: ${_dateFormat.format(customer.lastInvoiceDate!)}',
                      style: AppTextStyles.caption,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPopupMenu(CustomerModel customer) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert,
          size: 20, color: AppColors.textSecondary),
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      onSelected: (value) {
        switch (value) {
          case 'edit':
            context.push('/billing/customers/edit', extra: customer);
          case 'invoices':
            context.push('/billing/invoices');
          case 'delete':
            _deleteCustomer(customer);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
              SizedBox(width: 10),
              Text('Edit'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'invoices',
          child: Row(
            children: [
              Icon(Icons.receipt_long_outlined,
                  size: 18, color: AppColors.textSecondary),
              SizedBox(width: 10),
              Text('View Invoices'),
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
  // Main build
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final customersAsync = ref.watch(customersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text('Customers', style: AppTextStyles.headlineSmall),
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
      body: customersAsync.when(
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
                Text('Failed to load customers',
                    style: AppTextStyles.sectionTitle),
                const SizedBox(height: 6),
                Text(err.toString(),
                    style: AppTextStyles.metadata,
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(customersProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (allCustomers) {
          final customers = _applyFilters(allCustomers);

          if (customers.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.person_outline,
              title: allCustomers.isEmpty
                  ? 'No customers yet'
                  : 'No matching customers',
              subtitle: allCustomers.isEmpty
                  ? 'Add your first customer to start invoicing'
                  : 'Try adjusting your search or filter',
              actionLabel: allCustomers.isEmpty ? 'Add Customer' : null,
              onAction: allCustomers.isEmpty
                  ? () => context.push('/billing/customers/add')
                  : null,
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.only(top: 8, bottom: 100),
            itemCount: customers.length,
            itemBuilder: (_, i) => _buildCustomerCard(customers[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/billing/customers/add'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Add Customer'),
      ),
    );
  }
}
