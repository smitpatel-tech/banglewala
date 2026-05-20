import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/metal_management_provider.dart';
import '../providers/workers_provider.dart';

class MetalLedgerScreen extends ConsumerStatefulWidget {
  const MetalLedgerScreen({super.key});

  @override
  ConsumerState<MetalLedgerScreen> createState() => _MetalLedgerScreenState();
}

class _MetalLedgerScreenState extends ConsumerState<MetalLedgerScreen> {
  String? _selectedWorkerId;

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(workersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Metal Ledger',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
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
                  final rawBanglesWorkers = workers
                      .where((w) => w.workerType == 'raw_bangles' && w.isActive)
                      .toList();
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
                        items: rawBanglesWorkers.map((w) {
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
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.purple.shade700, Colors.deepPurple.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.purple.withValues(alpha: 0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Text(
            'Current Metal Balance',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 8),
          balanceAsync.when(
            loading: () => const CircularProgressIndicator(color: Colors.white),
            error: (e, _) => const Text('Error', style: TextStyle(color: Colors.redAccent)),
            data: (balance) => Text(
              '${balance.toStringAsFixed(3)} kg',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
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
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (ledger) {
        if (ledger.isEmpty) {
          return const Center(
            child: Text('No metal issued to this karigar yet.', style: TextStyle(color: Colors.grey)),
          );
        }

        return ListView.builder(
          physics: const BouncingScrollPhysics(),
          itemCount: ledger.length,
          itemBuilder: (context, index) {
            final entry = ledger[index];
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
                    color: Colors.green.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.arrow_downward_rounded, color: Colors.green.shade700),
                ),
                title: Text(
                  'Issued ${entry.weightKg.toStringAsFixed(3)} kg',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(DateFormat('dd MMM yyyy').format(entry.date)),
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
