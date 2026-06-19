import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/metal_management_provider.dart';
import '../providers/workers_provider.dart';
import 'issue_metal_screen.dart';

class MetalLedgerScreen extends ConsumerStatefulWidget {
  const MetalLedgerScreen({super.key});

  @override
  ConsumerState<MetalLedgerScreen> createState() => _MetalLedgerScreenState();
}

class _MetalLedgerScreenState extends ConsumerState<MetalLedgerScreen> {
  String? _selectedWorkerId;

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(workersByStageProvider('raw_bangles'));

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      // AppBar removed since it's now handled by the parent TabBarView
      floatingActionButton: _selectedWorkerId == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => DraggableScrollableSheet(
                    initialChildSize: 0.85,
                    maxChildSize: 0.95,
                    minChildSize: 0.5,
                    builder: (_, scrollController) => Container(
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        child: IssueMetalScreen(initialWorkerId: _selectedWorkerId),
                      ),
                    ),
                  ),
                );
              },
              backgroundColor: Colors.blue.shade700,
              icon: const Icon(Icons.add, color: Colors.white),
              label: const Text('Issue Metal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Worker Selection
              workersAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text('Error loading workers: $e'),
                data: (workers) {
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        hint: const Text('Select Karigar'),
                        value: _selectedWorkerId,
                        items: workers.map((w) {
                          return DropdownMenuItem(value: w.id, child: Text(w.name));
                        }).toList(),
                        onChanged: (val) {
                          setState(() => _selectedWorkerId = val);
                        },
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),

              if (_selectedWorkerId == null)
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.account_balance_wallet_outlined, size: 64, color: Colors.grey),
                        SizedBox(height: 16),
                        Text(
                          'Select a Karigar to view their metal ledger',
                          style: TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Balance Card
                      _buildBalanceCard(context, ref, _selectedWorkerId!),
                      const SizedBox(height: 20),
                      
                      const Text(
                        'Recent Metal Issued',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      const SizedBox(height: 12),
                      
                      // Ledger List
                      Expanded(
                        child: _buildLedgerList(context, ref, _selectedWorkerId!),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceCard(BuildContext context, WidgetRef ref, String workerId) {
    final balanceAsync = ref.watch(karigarMetalBalanceProvider(workerId));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple.shade700, Colors.deepPurple.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Current Balance',
            style: TextStyle(color: Colors.white70, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          balanceAsync.when(
            loading: () => const SizedBox(
                width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
            error: (e, _) => const Text('Error', style: TextStyle(color: Colors.redAccent)),
            data: (balance) => Text(
              '${balance.toStringAsFixed(3)} kg',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLedgerList(BuildContext context, WidgetRef ref, String workerId) {
    final ledgerAsync = ref.watch(karigarMetalLedgerProvider(workerId));

    return ledgerAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text(formatNetworkError(e))),
      data: (ledger) {
        if (ledger.isEmpty) {
          return const Center(
            child: Text('No transactions yet.', style: TextStyle(color: Colors.grey)),
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: ledger.length,
          itemBuilder: (context, index) {
            final entry = ledger[index];
            final isCredit = entry.isCredit;
            
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              elevation: 0,
              color: Colors.white,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                leading: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isCredit ? Colors.green.shade50 : Colors.red.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                    color: isCredit ? Colors.green.shade700 : Colors.red.shade700,
                  ),
                ),
                title: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        entry.description,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${isCredit ? '+' : '-'}${entry.weightKg.toStringAsFixed(3)} kg',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: isCredit ? Colors.green.shade700 : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(DateFormat('dd MMM yyyy, hh:mm a').format(entry.date)),
                    if (entry.notes != null)
                      Text(entry.notes!, style: const TextStyle(color: Colors.black54, fontSize: 12)),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
