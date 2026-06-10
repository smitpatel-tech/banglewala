import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import 'workers_list_screen.dart';
import 'bangles_sub_screen.dart';
import 'metal_ledger_screen.dart';
import 'hisab_sub_screen.dart';

class RawBanglesScreen extends StatefulWidget {
  const RawBanglesScreen({super.key});

  @override
  State<RawBanglesScreen> createState() => _RawBanglesScreenState();
}

class _RawBanglesScreenState extends State<RawBanglesScreen>
    with TickerProviderStateMixin {
  late final TabController _tabCtrl;

  static const _tabs = [
    (label: 'Bangles', icon: Icons.lens_blur_outlined),
    (label: 'Ledger', icon: Icons.history_edu_outlined),
    (label: 'Hisab', icon: Icons.account_balance_wallet_outlined),
    (label: 'Karigar', icon: Icons.people_alt_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: BackButton(
          color: AppColors.textPrimary,
          onPressed: () => context.pop(),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: AppColors.stageRaw.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.stageRaw.withValues(alpha: 0.3),
                ),
              ),
              child: Icon(
                Icons.lens_blur_rounded,
                color: AppColors.stageRaw,
                size: 16,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Raw Bangles',
              style: AppTextStyles.pageTitle,
            ),
          ],
        ),
        centerTitle: false,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(bottom: BorderSide(color: AppColors.border)),
            ),
            child: TabBar(
              controller: _tabCtrl,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelPadding: const EdgeInsets.symmetric(horizontal: 16),
              tabs: _tabs.map((t) => Tab(
                height: 46,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(t.icon, size: 16),
                    const SizedBox(width: 6),
                    Text(t.label),
                  ],
                ),
              )).toList(),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: const [
          BanglesSubScreen(),
          MetalLedgerScreen(),
          HisabSubScreen(),
          WorkersListScreen(),
        ],
      ),
    );
  }
}
