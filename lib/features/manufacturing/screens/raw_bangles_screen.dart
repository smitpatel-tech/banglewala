import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import 'workers_list_screen.dart';
import 'bangles_sub_screen.dart';
import 'metal_ledger_screen.dart';
import 'hisab_sub_screen.dart';

class RawBanglesScreen extends StatefulWidget {
  const RawBanglesScreen({super.key});

  @override
  State<RawBanglesScreen> createState() => _RawBanglesScreenState();
}

class _RawBanglesScreenState extends State<RawBanglesScreen> with TickerProviderStateMixin {
  late final TabController _tabCtrl;

  static const _tabs = [
    Tab(icon: Icon(Icons.lens_blur_outlined, size: 20), text: 'Bangles'),
    Tab(icon: Icon(Icons.history_edu_outlined, size: 20), text: 'Ledger'),
    Tab(icon: Icon(Icons.account_balance_wallet_outlined, size: 20), text: 'Hisab'),
    Tab(icon: Icon(Icons.people_alt_outlined, size: 20), text: 'Karigar'),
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
      backgroundColor: const Color(0xFFF8F9FA),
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
            Icon(Icons.lens_blur_rounded, color: AppColors.primary, size: 22),
            SizedBox(width: 8),
            Text(
              'Raw Bangles',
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
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
              tabs: _tabs,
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
