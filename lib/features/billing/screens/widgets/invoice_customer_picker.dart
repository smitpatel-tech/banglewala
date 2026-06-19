import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../models/customer_model.dart';
import '../../providers/create_invoice_provider.dart';
import '../../repositories/customers_repository.dart';

/// Customer search field + filtered list + selected customer tile.
///
/// Manages its own customer loading and search state internally.
/// Calls the [createInvoiceProvider] notifier directly on selection.
class InvoiceCustomerPicker extends ConsumerStatefulWidget {
  const InvoiceCustomerPicker({super.key});

  @override
  ConsumerState<InvoiceCustomerPicker> createState() =>
      _InvoiceCustomerPickerState();
}

class _InvoiceCustomerPickerState
    extends ConsumerState<InvoiceCustomerPicker> {
  bool _expanded = false;
  final _searchCtrl = TextEditingController();
  List<CustomerModel> _allCustomers = [];
  List<CustomerModel> _filtered = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() => _loading = true);
    try {
      final customers =
          await ref.read(customersRepositoryProvider).fetchCustomers();
      setState(() {
        _allCustomers = customers;
        _filtered = customers;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  void _filter(String q) {
    final lower = q.toLowerCase();
    setState(() {
      _filtered = _allCustomers.where((c) {
        return c.businessName.toLowerCase().contains(lower) ||
            (c.gstin?.toLowerCase().contains(lower) ?? false);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final customer =
        ref.watch(createInvoiceProvider).selectedCustomer;
    final notifier = ref.read(createInvoiceProvider.notifier);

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
          Text('Customer', style: AppTextStyles.headlineSmall),
          const SizedBox(height: 12),
          if (customer != null) ...[
            _SelectedCustomerTile(
              customer: customer,
              onClear: () => notifier.setCustomer(null),
            ),
          ] else if (!_expanded)
            GestureDetector(
              onTap: () => setState(() => _expanded = true),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search,
                        color: AppColors.textHint, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Search or select customer...',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: AppColors.textHint),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search or select customer...',
                prefixIcon: Icon(Icons.search, size: 20),
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: _filter,
            ),
            const SizedBox(height: 8),
            _loading
                ? const Center(child: CircularProgressIndicator())
                : Container(
                    constraints: const BoxConstraints(maxHeight: 200),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _filtered.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'No customers found',
                              style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary),
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            itemCount: _filtered.length,
                            itemBuilder: (ctx, i) {
                              final c = _filtered[i];
                              return ListTile(
                                dense: true,
                                title: Text(c.businessName,
                                    style: AppTextStyles.bodyMedium),
                                subtitle: c.gstin != null
                                    ? Text(c.gstin!,
                                        style: AppTextStyles.caption)
                                    : null,
                                trailing: c.state != 'Gujarat'
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.warningLight,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text('Interstate',
                                            style: AppTextStyles.caption
                                                .copyWith(
                                                    color:
                                                        AppColors.warning)),
                                      )
                                    : null,
                                onTap: () {
                                  notifier.setCustomer(c);
                                  setState(() {
                                    _expanded = false;
                                    _searchCtrl.clear();
                                  });
                                },
                              );
                            },
                          ),
                  ),
          ],
        ],
      ),
    );
  }
}

class _SelectedCustomerTile extends StatelessWidget {
  final CustomerModel customer;
  final VoidCallback onClear;
  const _SelectedCustomerTile(
      {required this.customer, required this.onClear});

  @override
  Widget build(BuildContext context) {
    final c = customer;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.primary,
            radius: 18,
            child: Text(
              c.businessName.substring(0, 1).toUpperCase(),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.businessName,
                    style: AppTextStyles.bodyMediumMedium),
                if (c.gstin != null)
                  Text(c.gstin!, style: AppTextStyles.caption),
                Row(
                  children: [
                    Text(c.state, style: AppTextStyles.caption),
                    if (!c.isGujaratCustomer) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.warningLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('IGST 3%',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.warning)),
                      ),
                    ] else ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.successLight,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('CGST+SGST',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.success)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close,
                size: 18, color: AppColors.textSecondary),
            onPressed: onClear,
          ),
        ],
      ),
    );
  }
}
