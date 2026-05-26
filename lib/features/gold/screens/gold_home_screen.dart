import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../features/auth/providers/auth_provider.dart';
import 'tabs/ungolded_bangles_tab.dart';
import 'tabs/gold_give_receive_tab.dart';
import 'tabs/gold_hisab_tab.dart';
import 'tabs/gold_karigar_tab.dart';

class GoldHomeScreen extends ConsumerStatefulWidget {
  const GoldHomeScreen({super.key});

  @override
  ConsumerState<GoldHomeScreen> createState() => _GoldHomeScreenState();
}

class _GoldHomeScreenState extends ConsumerState<GoldHomeScreen>
    with TickerProviderStateMixin {
  late final TabController _tabCtrl;
  int _currentIndex = 0;

  static const _tabs = [
    Tab(icon: Icon(Icons.workspace_premium_outlined, size: 20), text: 'Ungolded'),
    Tab(icon: Icon(Icons.swap_horiz_rounded, size: 20),          text: 'Work'),
    Tab(icon: Icon(Icons.account_balance_wallet_outlined, size: 20), text: 'Hisab'),
    Tab(icon: Icon(Icons.people_outline, size: 20),              text: 'Karigar'),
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
            _GoldBadge(),
            SizedBox(width: 10),
            Text(
              'Gold',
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
              labelColor: AppColors.stageGold,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.stageGold,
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
          UngoldedBanglesTab(),
          GoldGiveReceiveTab(),
          GoldHisabTab(),
          GoldKarigarTab(),
        ],
      ),
      floatingActionButton: _buildFab(isOwner),
    );
  }

  Widget? _buildFab(bool isOwner) {
    if (_currentIndex == 3) {
      return FloatingActionButton.extended(
        onPressed: () => context.push('/manufacturing/gold/karigar/add'),
        backgroundColor: AppColors.stageGold,
        icon: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
        label: const Text('Add Karigar',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
      );
    }
    return null;
  }
}

class _GoldBadge extends StatelessWidget {
  const _GoldBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.stageGold.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.workspace_premium_rounded,
          color: AppColors.stageGold, size: 18),
    );
  }
}
