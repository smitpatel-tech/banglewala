import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/supabase_service.dart';
import '../../../shared/models/metal_purchase_model.dart';
import '../../../shared/models/metal_ledger_model.dart';
import '../../../shared/models/karigar_metal_given_model.dart';
import '../../../shared/models/scrap_log_model.dart';
import '../repositories/metal_management_repository.dart';
import 'stage_transaction_provider.dart';

/// Provider for the MetalManagementRepository.
final metalManagementRepositoryProvider = Provider<MetalManagementRepository>((ref) {
  return MetalManagementRepository(supabase: SupabaseService.client);
});

class MetalPurchaseFilterMonthNotifier extends Notifier<DateTime?> {
  @override
  DateTime? build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  void setMonth(DateTime? month) {
    state = month;
  }
}

/// NotifierProvider to hold the currently selected month/year filter for metal purchases.
/// Defaults to the current month. Set to null for "All Time".
final metalPurchaseFilterMonthProvider = NotifierProvider<MetalPurchaseFilterMonthNotifier, DateTime?>(
  MetalPurchaseFilterMonthNotifier.new
);

/// FutureProvider to fetch metal purchases.
final metalPurchasesProvider = FutureProvider<List<MetalPurchaseModel>>((ref) async {
  final repository = ref.watch(metalManagementRepositoryProvider);
  final filterMonth = ref.watch(metalPurchaseFilterMonthProvider);
  return repository.getMetalPurchases(filterMonth: filterMonth);
});

/// FutureProviderFamily to fetch metal issues linked to a specific purchase.
final purchaseIssuesProvider = FutureProvider.family<List<Map<String, dynamic>>, String>((ref, purchaseId) async {
  final repository = ref.watch(metalManagementRepositoryProvider);
  return repository.getIssuesForPurchase(purchaseId);
});

/// FutureProvider to fetch scrap logs.
final scrapLogsProvider = FutureProvider<List<ScrapLogModel>>((ref) async {
  final repository = ref.watch(metalManagementRepositoryProvider);
  final filterMonth = ref.watch(metalPurchaseFilterMonthProvider);
  return repository.fetchScrapLogs(filterMonth: filterMonth);
});

/// FutureProviderFamily to fetch a karigar's metal balance.
final karigarMetalBalanceProvider = FutureProvider.family<double, String>((ref, workerId) async {
  final repository = ref.watch(metalManagementRepositoryProvider);
  return repository.fetchKarigarMetalBalance(workerId);
});

/// FutureProviderFamily to fetch a karigar's metal ledger.
final karigarMetalLedgerProvider = FutureProvider.family<List<MetalLedgerEntry>, String>((ref, workerId) async {
  final repository = ref.watch(metalManagementRepositoryProvider);
  return repository.getKarigarMetalLedger(workerId);
});

/// FutureProviderFamily to fetch a karigar's metal currently in processing.
final karigarMetalInProcessingProvider = FutureProvider.family<double, String>((ref, workerId) async {
  final repository = ref.watch(metalManagementRepositoryProvider);
  return repository.fetchKarigarMetalInProcessing(workerId);
});

/// Notifier to handle adding metal purchases and issuing metal.
class MetalManagementActionNotifier extends Notifier<AsyncValue<void>> {
  @override
  AsyncValue<void> build() {
    return const AsyncValue.data(null);
  }

  Future<bool> addPurchase(MetalPurchaseModel purchase) async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(metalManagementRepositoryProvider);
      await repository.addMetalPurchase(purchase);
      ref.invalidate(metalPurchasesProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<String?> issueMetalToKarigar(KarigarMetalGivenModel issueRecord) async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(metalManagementRepositoryProvider);
      await repository.issueMetalToKarigar(issueRecord);
      ref.invalidate(karigarMetalBalanceProvider(issueRecord.workerId));
      ref.invalidate(karigarMetalLedgerProvider(issueRecord.workerId));
      ref.invalidate(metalPurchasesProvider);
      state = const AsyncValue.data(null);
      return null;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return e.toString();
    }
  }

  Future<bool> cancelGiveWork(String transactionId, String workerId) async {
    state = const AsyncValue.loading();
    try {
      final repository = ref.read(metalManagementRepositoryProvider);
      await repository.cancelGiveWork(transactionId);
      // Refresh all affected providers instantly
      ref.invalidate(karigarMetalBalanceProvider(workerId));
      ref.invalidate(karigarMetalInProcessingProvider(workerId));
      ref.invalidate(rawBanglesTransactionsProvider);
      ref.invalidate(recentTransactionsProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

/// Provider for the MetalManagementActionNotifier.
final metalManagementActionProvider =
    NotifierProvider<MetalManagementActionNotifier, AsyncValue<void>>(
  MetalManagementActionNotifier.new,
);
