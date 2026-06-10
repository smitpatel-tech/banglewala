import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import 'tabs/unpacked_batches_tab.dart';
import 'tabs/packaging_types_tab.dart';

import 'tabs/active_packaging_batches_tab.dart';

class PackagingHomeScreen extends StatelessWidget {
  const PackagingHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: BackButton(
            color: Colors.black87,
            onPressed: () => context.pop(),
          ),
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.stagePackaging.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.local_shipping_rounded,
                  color: AppColors.stagePackaging,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Packaging',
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
              child: const TabBar(
                tabs: [
                  Tab(
                    icon: Icon(Icons.inbox_rounded, size: 20),
                    text: 'Unpacked',
                  ),
                  Tab(
                    icon: Icon(Icons.cached_rounded, size: 20),
                    text: 'Active',
                  ),
                  Tab(
                    icon: Icon(Icons.inventory_2_rounded, size: 20),
                    text: 'Types',
                  ),
                ],
                labelColor: AppColors.stagePackaging,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.stagePackaging,
                indicatorWeight: 3,
                labelStyle:
                    const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
                unselectedLabelStyle:
                    const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
              ),
            ),
          ),
        ),
        body: const TabBarView(
          children: [
            UnpackedBatchesTab(),
            ActivePackagingBatchesTab(),
            PackagingTypesTab(),
          ],
        ),
      ),
    );
  }
}
