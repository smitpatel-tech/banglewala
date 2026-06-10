import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../features/auth/providers/auth_provider.dart';

/// Persistent bottom-navigation shell that wraps all authenticated screens.
/// Bottom navbar always visible. No top AppBar — each screen controls its own.
/// Owner: Dashboard | Factory | Inventory | Billing
/// Manager: Dashboard | Factory | Inventory
class AppShell extends ConsumerWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  static const _ownerRoutes = [
    '/dashboard',
    '/manufacturing',
    '/inventory',
    '/billing',
  ];

  static const _managerRoutes = [
    '/dashboard',
    '/manufacturing',
    '/inventory',
  ];

  static const _tabMeta = {
    '/dashboard': (
      label: 'Dashboard',
      labelGu: 'ડૅશ',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    '/manufacturing': (
      label: 'Factory',
      labelGu: 'ઉત્પાદન',
      icon: Icons.factory_outlined,
      activeIcon: Icons.factory_rounded,
    ),
    '/inventory': (
      label: 'Inventory',
      labelGu: 'ઇન્વેન્ટ.',
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
    ),
    '/billing': (
      label: 'Billing',
      labelGu: 'બિલ',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long_rounded,
    ),
  };

  int _currentIndex(bool isOwner, String location) {
    final routes = isOwner ? _ownerRoutes : _managerRoutes;
    final idx = routes.indexWhere((r) => location.startsWith(r));
    return idx < 0 ? 0 : idx;
  }

  void _onTabTap(BuildContext context, bool isOwner, int index) {
    final routes = isOwner ? _ownerRoutes : _managerRoutes;
    if (index < routes.length) context.go(routes[index]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isOwner = ref.watch(isOwnerProvider);
    final profile = ref.watch(currentProfileProvider);
    final isGu = profile?.languagePref == 'gu';

    final location = GoRouterState.of(context).uri.toString();

    // Settings screens and create-invoice are standalone — no shell chrome
    if (location.startsWith('/settings') ||
        location.startsWith('/billing/invoices/create')) {
      return child;
    }

    final routes = isOwner ? _ownerRoutes : _managerRoutes;
    final currentIndex = _currentIndex(isOwner, location);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: child,
      bottomNavigationBar: _buildBottomNav(
          context, routes, currentIndex, isOwner, isGu),
    );
  }

  Widget _buildBottomNav(
    BuildContext context,
    List<String> routes,
    int currentIndex,
    bool isOwner,
    bool isGu,
  ) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (i) => _onTabTap(context, isOwner, i),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primaryLight,
        height: 64,
        animationDuration: const Duration(milliseconds: 180),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: routes.map((route) {
          final meta = _tabMeta[route]!;
          return NavigationDestination(
            icon: Icon(
              meta.icon,
              color: AppColors.neutralIndicator,
              size: 22,
            ),
            selectedIcon: Icon(
              meta.activeIcon,
              color: AppColors.primary,
              size: 22,
            ),
            label: isGu ? meta.labelGu : meta.label,
            tooltip: '',
          );
        }).toList(),
      ),
    );
  }
}
