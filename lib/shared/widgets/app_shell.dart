import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../../features/auth/providers/auth_provider.dart';

/// The persistent bottom-navigation shell that wraps all authenticated screens.
/// Owner sees: Manufacturing | Inventory | Billing  + Settings icon in AppBar.
/// Manager sees: Manufacturing | Inventory           + Language toggle only.
class AppShell extends ConsumerWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  static const _ownerRoutes = [
    '/manufacturing',
    '/inventory',
    '/billing',
  ];

  static const _managerRoutes = [
    '/manufacturing',
    '/inventory',
  ];

  // Map each tab route to its label / icon
  static const _tabMeta = {
    '/manufacturing': (
      label: 'Manufacturing',
      labelGu: 'ઉત્પાદન',
      icon: Icons.factory_outlined,
      activeIcon: Icons.factory,
    ),
    '/inventory': (
      label: 'Inventory',
      labelGu: 'ઇન્વેન્ટરી',
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2,
    ),
    '/billing': (
      label: 'Billing',
      labelGu: 'બિલિંગ',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long,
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
    final routes = isOwner ? _ownerRoutes : _managerRoutes;
    final currentIndex = _currentIndex(isOwner, location);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(context, ref, isOwner, isGu, location),
      body: child,
      bottomNavigationBar: _buildBottomNav(
          context, routes, currentIndex, isOwner, isGu),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    WidgetRef ref,
    bool isOwner,
    bool isGu,
    String location,
  ) {
    String title = _titleForRoute(location, isGu);

    return AppBar(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      centerTitle: false,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.primary, AppColors.primaryLight],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child: Text('💎', style: TextStyle(fontSize: 16)),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: AppTextStyles.headlineSmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      actions: [
        // Language toggle — always visible
        _LanguageToggleButton(),
        // Settings — owner only, shown as icon
        if (isOwner)
          IconButton(
            icon: const Icon(Icons.settings_outlined,
                color: AppColors.textSecondary),
            tooltip: isGu ? 'સેટિંગ્સ' : 'Settings',
            onPressed: () => context.go('/settings'),
          ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: AppColors.border),
      ),
    );
  }

  String _titleForRoute(String location, bool isGu) {
    if (location.startsWith('/manufacturing')) {
      return isGu ? 'ઉત્પાદન' : 'Manufacturing';
    } else if (location.startsWith('/inventory')) {
      return isGu ? 'ઇન્વેન્ટરી' : 'Inventory';
    } else if (location.startsWith('/billing')) {
      return isGu ? 'બિલિંગ' : 'Billing';
    } else if (location.startsWith('/settings')) {
      return isGu ? 'સેટિંગ્સ' : 'Settings';
    }
    return 'BangleERP';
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
        indicatorColor: AppColors.primaryContainer,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: routes.map((route) {
          final meta = _tabMeta[route]!;
          return NavigationDestination(
            icon: Icon(meta.icon, color: AppColors.textSecondary),
            selectedIcon: Icon(meta.activeIcon, color: AppColors.primary),
            label: isGu ? meta.labelGu : meta.label,
          );
        }).toList(),
      ),
    );
  }
}

/// Small button that shows the current language and toggles on tap.
class _LanguageToggleButton extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(currentProfileProvider);
    final isGu = profile?.languagePref == 'gu';

    return Tooltip(
      message: isGu ? 'Switch to English' : 'ગુજરાતીમાં બદલો',
      child: InkWell(
        onTap: () => ref.read(authProvider.notifier).toggleLanguage(),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            isGu ? 'EN' : 'ગુ',
            style: AppTextStyles.labelMedium.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
