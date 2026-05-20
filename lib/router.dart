import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/providers/auth_provider.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/billing/screens/billing_home_screen.dart';
import '../features/inventory/screens/inventory_home_screen.dart';
import '../features/inventory/screens/designs_list_screen.dart';
import '../features/inventory/screens/add_design_screen.dart';
import '../features/inventory/screens/edit_design_screen.dart';
import '../features/manufacturing/screens/manufacturing_home_screen.dart';
import '../features/manufacturing/screens/bangles_sub_screen.dart';
import '../features/manufacturing/screens/hisab_sub_screen.dart';
import '../features/manufacturing/screens/karigar_hisab_detail_screen.dart';
import '../features/manufacturing/screens/raw_bangles_screen.dart';
import '../features/manufacturing/screens/issue_metal_screen.dart';
import '../features/manufacturing/screens/metal_ledger_screen.dart';
import '../features/manufacturing/screens/metal_purchases_screen.dart';
import '../features/manufacturing/screens/stage_transaction_form_screen.dart';
import '../features/manufacturing/screens/worker_form_screen.dart';
import '../shared/models/worker_model.dart';
import '../shared/models/design_model.dart';
import '../features/manufacturing/screens/workers_list_screen.dart';
import '../features/settings/screens/settings_home_screen.dart';
import '../shared/widgets/app_shell.dart';

/// Creates the GoRouter instance. Placed in a Riverpod provider so it can
/// react to auth state changes via [refreshListenable].
final routerProvider = Provider<GoRouter>((ref) {
  // A ValueNotifier that changes whenever auth state changes,
  // which triggers GoRouter to re-evaluate redirects.
  final refreshListenable = AuthRefreshListenable(ref);

  return GoRouter(
    initialLocation: '/manufacturing',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isLoading = authState is AuthLoading;
      final isAuthenticated = authState is AuthAuthenticated;
      final isOwner = authState is AuthAuthenticated
          ? authState.profile.isOwner
          : false;

      final isOnLogin = state.uri.path == '/login';

      // Still loading — stay put
      if (isLoading) return null;

      // Not authenticated → go to login
      if (!isAuthenticated) {
        return isOnLogin ? null : '/login';
      }

      // Authenticated + on login → go to manufacturing
      if (isOnLogin) return '/manufacturing';

      // Manager trying to access owner-only routes → redirect
      if (!isOwner) {
        final path = state.uri.path;
        if (path.startsWith('/billing') || path.startsWith('/settings')) {
          return '/manufacturing';
        }
      }

      return null; // No redirect needed
    },
    routes: [
      // ── Unauthenticated ────────────────────────────────────────────────
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => NoTransitionPage(
          child: const LoginScreen(),
        ),
      ),

      // ── Authenticated Shell ────────────────────────────────────────────
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/manufacturing',
            pageBuilder: (context, state) => NoTransitionPage(
              child: const ManufacturingHomeScreen(),
            ),
            routes: [
              GoRoute(
                path: 'metal-purchase',
                builder: (context, state) => const MetalPurchasesScreen(),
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
            ],
          ),
          GoRoute(
            path: '/billing',
            pageBuilder: (context, state) => NoTransitionPage(
              child: const BillingHomeScreen(),
            ),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) => NoTransitionPage(
              child: const SettingsHomeScreen(),
            ),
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
