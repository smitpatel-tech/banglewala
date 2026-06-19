import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/splash/screens/splash_screen.dart';
import 'features/billing/screens/billing_home_screen.dart';
import 'features/billing/screens/customer_list_screen.dart';
import 'features/billing/screens/customer_form_screen.dart';
import 'features/billing/screens/invoice_list_screen.dart';
import 'features/billing/screens/create_invoice_screen.dart';
import 'features/billing/screens/invoice_detail_screen.dart';
import 'features/billing/screens/outstanding_report_screen.dart';
import 'features/billing/models/customer_model.dart';
import 'features/inventory/screens/inventory_home_screen.dart';
import 'features/inventory/screens/designs_list_screen.dart';
import 'features/inventory/screens/add_design_screen.dart';
import 'features/inventory/screens/edit_design_screen.dart';
import 'features/inventory/screens/stock_list_screen.dart';
import 'features/inventory/screens/add_stock_screen.dart';
import 'features/inventory/screens/design_stock_detail_screen.dart';
import 'features/inventory/providers/stock_providers.dart' show DesignStockSummary;
import '../features/manufacturing/screens/manufacturing_home_screen.dart';
import '../features/manufacturing/screens/bangles_sub_screen.dart';
import '../features/manufacturing/screens/hisab_sub_screen.dart';
import '../features/manufacturing/screens/karigar_hisab_detail_screen.dart';
import '../features/manufacturing/screens/raw_bangles_screen.dart';
import '../features/manufacturing/screens/issue_metal_screen.dart';
import '../features/manufacturing/screens/metal_ledger_screen.dart';
import '../features/manufacturing/screens/metal_screen.dart';
import '../features/manufacturing/screens/stage_transaction_form_screen.dart';
import '../features/manufacturing/screens/worker_form_screen.dart';
import 'shared/models/worker_model.dart';
import 'shared/models/design_model.dart';
import 'features/manufacturing/screens/workers_list_screen.dart';
import 'features/settings/screens/settings_home_screen.dart';
import 'features/settings/screens/business_profile_screen.dart';
import 'features/dashboard/screens/dashboard_home_screen.dart';
import 'features/dashboard/screens/dashboard_batches_screen.dart';
import 'features/dashboard/screens/batch_timeline_screen.dart';
import 'features/dashboard/models/batch_tracking_model.dart';
import 'features/dashboard/screens/sales_dashboard_screen.dart';
import 'shared/widgets/app_shell.dart';
// ── Polish Section ─────────────────────────────────────────────────────────
import 'features/polish/screens/polish_home_screen.dart';
import 'features/polish/screens/polish_give_work_screen.dart';
import 'features/polish/screens/polish_receive_work_screen.dart';
import 'features/polish/screens/polish_hisab_detail_screen.dart';
import 'features/polish/screens/polish_karigar_form_screen.dart';
// ── Gold Section ────────────────────────────────────────────────────────────
import 'features/gold/screens/gold_home_screen.dart';
import 'features/gold/screens/gold_give_work_screen.dart';
import 'features/gold/screens/gold_receive_work_screen.dart';
import 'features/gold/screens/gold_hisab_detail_screen.dart';
import 'features/gold/screens/gold_karigar_form_screen.dart';
// ── Mena Section ────────────────────────────────────────────────────────────
import 'features/mena/screens/mena_home_screen.dart';
import 'features/mena/screens/mena_give_work_screen.dart';
import 'features/mena/screens/mena_receive_work_screen.dart';
import 'features/mena/screens/mena_hisab_detail_screen.dart';
import 'features/mena/screens/mena_karigar_form_screen.dart';
// ── Packaging Section ───────────────────────────────────────────────────────
import 'features/packaging/screens/packaging_home_screen.dart';
import 'features/packaging/screens/pack_batch_screen.dart';
import 'features/packaging/screens/complete_batch_screen.dart';
/// Creates the GoRouter instance. Placed in a Riverpod provider so it can
/// react to auth state changes via [refreshListenable].
final routerProvider = Provider<GoRouter>((ref) {
  // A ValueNotifier that changes whenever auth state changes,
  // which triggers GoRouter to re-evaluate redirects.
  final refreshListenable = AuthRefreshListenable(ref);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isLoading = authState is AuthLoading;
      final isAuthenticated = authState is AuthAuthenticated;
      final isOwner = authState is AuthAuthenticated
          ? authState.profile.isOwner
          : false;

      final isOnLogin = state.uri.path == '/login';
      final isOnSplash = state.uri.path == '/splash';

      // If we're on the splash screen, let it handle its own delay/routing
      if (isOnSplash) return null;

      // Still loading — stay put
      if (isLoading) return null;

      // Not authenticated → go to login
      if (!isAuthenticated) {
        return isOnLogin ? null : '/login';
      }

      // Authenticated + on login → go to dashboard
      if (isOnLogin) return '/dashboard';

      // Manager trying to access owner-only routes → redirect
      if (!isOwner) {
        final path = state.uri.path;
        if (path.startsWith('/billing') || path.startsWith('/settings')) {
          return '/dashboard';
        }
      }

      return null; // No redirect needed
    },
    routes: [
      // ── Splash ─────────────────────────────────────────────────────────
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: SplashScreen(),
        ),
      ),

      // ── Unauthenticated ────────────────────────────────────────────────
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => const NoTransitionPage(
          child: LoginScreen(),
        ),
      ),

      // ── Authenticated Shell ────────────────────────────────────────────
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: DashboardHomeScreen(),
            ),
            routes: [
              GoRoute(
                path: 'batches',
                builder: (context, state) => const DashboardBatchesScreen(),
              ),
              GoRoute(
                path: 'batch/:id',
                builder: (context, state) {
                  final batch = state.extra as BatchTrackingModel;
                  return BatchTimelineScreen(batch: batch);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/sales',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: SalesDashboardScreen(),
            ),
          ),
          GoRoute(
            path: '/manufacturing',
            pageBuilder: (context, state) => NoTransitionPage(
              child: const ManufacturingHomeScreen(),
            ),
            routes: [
              GoRoute(
                path: 'metal-purchase',
                builder: (context, state) => const MetalScreen(),
              ),
              GoRoute(
                path: 'workers',
                builder: (context, state) => const WorkersListScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (context, state) {
                      final worker = state.extra as WorkerModel?;
                      return WorkerFormScreen(worker: worker);
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'raw-bangles',
                builder: (context, state) => const RawBanglesScreen(),
                routes: [
                  GoRoute(
                    path: 'issue-metal',
                    builder: (context, state) => const IssueMetalScreen(),
                  ),
                  GoRoute(
                    path: 'metal-ledger',
                    builder: (context, state) => const MetalLedgerScreen(),
                  ),
                  GoRoute(
                    path: 'bangles',
                    builder: (context, state) => const BanglesSubScreen(),
                  ),
                  GoRoute(
                    path: 'hisab',
                    builder: (context, state) => const HisabSubScreen(),
                    routes: [
                      GoRoute(
                        path: ':workerId',
                        builder: (context, state) {
                          final workerId = state.pathParameters['workerId']!;
                          return KarigarHisabDetailScreen(workerId: workerId);
                        },
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'give-work',
                builder: (context, state) {
                  final stage = (state.extra as Map<String, dynamic>?)?['stage'] as String?;
                  return StageTransactionFormScreen(isGive: true, initialStage: stage);
                },
              ),
              GoRoute(
                path: 'receive-work',
                builder: (context, state) {
                  final stage = (state.extra as Map<String, dynamic>?)?['stage'] as String?;
                  return StageTransactionFormScreen(isGive: false, initialStage: stage);
                },
              ),
              // ── Polish ──────────────────────────────────────────────────
              GoRoute(
                path: 'polish',
                builder: (context, state) => const PolishHomeScreen(),
                routes: [
                  GoRoute(
                    path: 'give-work',
                    builder: (context, state) => const PolishGiveWorkScreen(),
                  ),
                  GoRoute(
                    path: 'receive-work',
                    builder: (context, state) =>
                        const PolishReceiveWorkScreen(),
                  ),
                  GoRoute(
                    path: 'hisab/:workerId',
                    builder: (context, state) {
                      final workerId =
                          state.pathParameters['workerId']!;
                      final extra =
                          state.extra as Map<String, dynamic>? ?? {};
                      return PolishHisabDetailScreen(
                        workerId: workerId,
                        hisabMonth: extra['hisabMonth'] as String? ?? '',
                        workerName: extra['workerName'] as String?,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'karigar/add',
                    builder: (context, state) {
                      final worker = state.extra as WorkerModel?;
                      return PolishKarigarFormScreen(worker: worker);
                    },
                  ),
                ],
              ),
              // ── Gold ────────────────────────────────────────────────────────
              GoRoute(
                path: 'gold',
                builder: (context, state) => const GoldHomeScreen(),
                routes: [
                  GoRoute(
                    path: 'give-work',
                    builder: (context, state) => const GoldGiveWorkScreen(),
                  ),
                  GoRoute(
                    path: 'receive-work',
                    builder: (context, state) => const GoldReceiveWorkScreen(),
                  ),
                  GoRoute(
                    path: 'hisab/:workerId',
                    builder: (context, state) {
                      final workerId = state.pathParameters['workerId']!;
                      final extra = state.extra as Map<String, dynamic>? ?? {};
                      return GoldHisabDetailScreen(
                        workerId: workerId,
                        hisabMonth: extra['hisabMonth'] as String? ?? '',
                        workerName: extra['workerName'] as String?,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'karigar/add',
                    builder: (context, state) {
                      final worker = state.extra as WorkerModel?;
                      return GoldKarigarFormScreen(worker: worker);
                    },
                  ),
                ],
              ),
              // ── Mena ────────────────────────────────────────────────────────
              GoRoute(
                path: 'mena',
                builder: (context, state) => const MenaHomeScreen(),
                routes: [
                  GoRoute(
                    path: 'give-work',
                    builder: (context, state) => const MenaGiveWorkScreen(),
                  ),
                  GoRoute(
                    path: 'receive-work',
                    builder: (context, state) => const MenaReceiveWorkScreen(),
                  ),
                  GoRoute(
                    path: 'hisab/:workerId',
                    builder: (context, state) {
                      final workerId = state.pathParameters['workerId']!;
                      final extra = state.extra as Map<String, dynamic>? ?? {};
                      return MenaHisabDetailScreen(
                        workerId: workerId,
                        hisabMonth: extra['hisabMonth'] as String? ?? '',
                        workerName: extra['workerName'] as String?,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'karigar/add',
                    builder: (context, state) {
                      final worker = state.extra as WorkerModel?;
                      return MenaKarigarFormScreen(worker: worker);
                    },
                  ),
                ],
              ),
              // ── Packaging ───────────────────────────────────────────────────
              GoRoute(
                path: 'packaging',
                builder: (context, state) => const PackagingHomeScreen(),
                routes: [
                  GoRoute(
                    path: 'pack-batch',
                    builder: (context, state) {
                      final batch = state.extra as BatchTrackingModel;
                      return StartPackagingScreen(batch: batch);
                    },
                  ),
                  GoRoute(
                    path: 'complete-batch',
                    builder: (context, state) {
                      final batch = state.extra as BatchTrackingModel;
                      return CompletePackagingScreen(batch: batch);
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/inventory',
            pageBuilder: (context, state) => NoTransitionPage(
              child: const InventoryHomeScreen(),
            ),
            routes: [
              GoRoute(
                path: 'designs',
                builder: (context, state) => const DesignsListScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (context, state) => const AddDesignScreen(),
                  ),
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) {
                      final design = state.extra as DesignModel;
                      return EditDesignScreen(design: design);
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'stock',
                builder: (context, state) => const StockListScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (context, state) => const AddStockScreen(),
                  ),
                  GoRoute(
                    path: 'design',
                    builder: (context, state) {
                      final summary = state.extra as DesignStockSummary;
                      return DesignStockDetailScreen(summary: summary);
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/billing',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: BillingHomeScreen(),
            ),
            routes: [
              // ── Customers ─────────────────────────────────────────────────
              GoRoute(
                path: 'customers',
                builder: (context, state) => const CustomerListScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    builder: (context, state) =>
                        const CustomerFormScreen(),
                  ),
                  GoRoute(
                    path: 'edit',
                    builder: (context, state) {
                      final customer = state.extra as CustomerModel?;
                      return CustomerFormScreen(customer: customer);
                    },
                  ),
                ],
              ),
              // ── Invoices ──────────────────────────────────────────────────
              GoRoute(
                path: 'invoices',
                builder: (context, state) => const InvoiceListScreen(),
                routes: [
                  GoRoute(
                    path: 'create',
                    builder: (context, state) =>
                        const CreateInvoiceScreen(),
                  ),
                  GoRoute(
                    path: ':invoiceId',
                    builder: (context, state) {
                      final id = state.pathParameters['invoiceId']!;
                      return InvoiceDetailScreen(invoiceId: id);
                    },
                  ),
                ],
              ),
              // ── Reports ───────────────────────────────────────────────────
              GoRoute(
                path: 'outstanding',
                builder: (context, state) =>
                    const OutstandingReportScreen(),
              ),
            ],
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => NoTransitionPage(
              child: const SettingsHomeScreen(),
            ),
            routes: [
              GoRoute(
                path: 'profile',
                builder: (context, state) => const BusinessProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

/// A [Listenable] that notifies GoRouter whenever the auth state changes.
class AuthRefreshListenable extends ChangeNotifier {
  AuthRefreshListenable(Ref ref) {
    ref.listen<AuthState>(authProvider, (prev, next) => notifyListeners());
  }
}
