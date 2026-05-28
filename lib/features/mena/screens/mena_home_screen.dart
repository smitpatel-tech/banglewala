import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../features/auth/providers/auth_provider.dart';
import 'tabs/give_receive_tab.dart';
import 'tabs/hisab_tab.dart';
import 'tabs/karigar_tab.dart';
import 'tabs/stock_tab.dart';

class MenaHomeScreen extends ConsumerStatefulWidget {
  const MenaHomeScreen({super.key});

  @override
  ConsumerState<MenaHomeScreen> createState() => _MenaHomeScreenState();
}

class _MenaHomeScreenState extends ConsumerState<MenaHomeScreen>
    with TickerProviderStateMixin {
  late final TabController _tabCtrl;
  int _currentIndex = 0;

  static const _tabs = [
    Tab(icon: Icon(Icons.inventory_2_outlined, size: 20), text: 'Stock'),
    Tab(icon: Icon(Icons.swap_horiz_rounded, size: 20),   text: 'Work'),
    Tab(icon: Icon(Icons.account_balance_wallet_outlined, size: 20), text: 'Hisab'),
    Tab(icon: Icon(Icons.people_outline, size: 20),       text: 'Karigar'),
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) {
        setState(() => _currentIndex = _tabCtrl.index);
      }
    });
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isOwner = ref.watch(isOwnerProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: BackButton(
          color: Colors.black87,
          onPressed: () => context.pop(),
        ),
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MenaBadge(),
            SizedBox(width: 10),
            Text(
              'Mena',
              style: TextStyle(
                color: Colors.black87,
                fontWeight: FontWeight.w700,
                fontSize: 22,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        centerTitle: false,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: TabBar(
              controller: _tabCtrl,
              labelColor: AppColors.stageMena,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.stageMena,
              indicatorWeight: 3,
              labelStyle: const TextStyle(
                  fontWeight: FontWeight.w600, fontSize: 11),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
              tabs: _tabs,
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          MenaStockTab(),
          GiveReceiveTab(),
          HisabTab(),
          KarigarTab(),
        ],
      ),
      // FAB: Add Karigar (Tab 3) / Give Work (Tab 1)
      floatingActionButton: _buildFab(isOwner),
    );
  }

  Widget? _buildFab(bool isOwner) {
    if (_currentIndex == 3) {
      // Karigar tab — always show Add Karigar
      return FloatingActionButton.extended(
        onPressed: () => context.push('/manufacturing/mena/karigar/add'),
        backgroundColor: AppColors.stageMena,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add Karigar'),
      );
    }
    // Work tab already has Give Work / Receive Work buttons in its bottom bar.
    return null;
  }
}

class _MenaBadge extends StatelessWidget {
  const _MenaBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.stageMena.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.auto_awesome_rounded,
          color: AppColors.stageMena, size: 18),
    );
  }
}
