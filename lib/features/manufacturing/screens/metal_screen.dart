import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../providers/metal_management_provider.dart';
import '../../polish/providers/polish_providers.dart';
import 'widgets/purchases_tab.dart';
import 'widgets/rejections_tab.dart';
import 'widgets/scrap_tab.dart';

/// Metal inventory screen with three tabs:
///   1. Purchases  — raw metal stock bought from suppliers
///   2. Rejection  — metal returned from polish karigar rejections
///   3. Scrap      — unusable metal logged from the gold stage
class MetalScreen extends ConsumerWidget {
  const MetalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          title: const Text(
            'Metal',
            style: TextStyle(
              color: Colors.black87,
              fontWeight: FontWeight.w700,
              fontSize: 22,
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.black87),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                // ignore: unused_result
                ref.refresh(metalPurchasesProvider);
                // ignore: unused_result
                ref.refresh(polishRejectionsProvider);
                // ignore: unused_result
                ref.refresh(scrapLogsProvider);
              },
            ),
          ],
          bottom: const TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            labelStyle:
                TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            tabs: [
              Tab(
                  icon: Icon(Icons.inventory_2_outlined, size: 18),
                  text: 'Purchases'),
              Tab(
                  icon: Icon(Icons.block_outlined, size: 18),
                  text: 'Rejection'),
              Tab(
                  icon: Icon(Icons.delete_outline, size: 18),
                  text: 'Scrap'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            PurchasesTab(),
            RejectionsTab(),
            ScrapTab(),
          ],
        ),
        floatingActionButton: const PurchasesFab(),
      ),
    );
  }
}
