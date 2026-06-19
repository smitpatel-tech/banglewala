import 'package:bangle_erp/core/utils/error_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../features/auth/providers/auth_provider.dart';
import '../../../../shared/models/worker_model.dart';
import '../../../../shared/widgets/empty_state_widget.dart';
import '../../../../shared/widgets/loading_widget.dart';
import '../../providers/polish_providers.dart';

class KarigarTab extends ConsumerStatefulWidget {
  const KarigarTab({super.key});

  @override
  ConsumerState<KarigarTab> createState() => _KarigarTabState();
}

class _KarigarTabState extends ConsumerState<KarigarTab> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final workersAsync = ref.watch(polishWorkersProvider);
    final isOwner      = ref.watch(isOwnerProvider);

    return Column(
      children: [
        // Search bar
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'Search karigar…',
              prefixIcon: const Icon(Icons.search, size: 20),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border)),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.border)),
            ),
            onChanged: (v) => setState(() => _search = v.toLowerCase()),
          ),
        ),
        // List
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(polishWorkersProvider),
            child: workersAsync.when(
              data: (workers) {
                final filtered = _search.isEmpty
                    ? workers
                    : workers
                        .where((w) =>
                            w.name.toLowerCase().contains(_search) ||
                            (w.contact?.contains(_search) ?? false))
                        .toList();

                if (filtered.isEmpty) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 100),
                      EmptyStateWidget(
                        icon: Icons.people_outline,
                        title: 'No Karigar Found',
                        subtitle: 'Add a polish karigar to get started.',
                        actionLabel: 'Add Karigar',
                        onAction: () =>
                            context.push('/manufacturing/polish/karigar/add'),
                      ),
                    ],
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) => _KarigarCard(
                    worker: filtered[i],
                    isOwner: isOwner,
                  ),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(16),
                child: ShimmerLoading(itemCount: 5),
              ),
              error: (e, _) => Center(child: Text(formatNetworkError(e))),
            ),
          ),
        ),
      ],
    );
  }
}

class _KarigarCard extends StatelessWidget {
  final WorkerModel worker;
  final bool isOwner;
  const _KarigarCard({required this.worker, required this.isOwner});

  Color get _statusColor {
    switch (worker.status) {
      case 'active':   return AppColors.success;
      case 'vacation': return AppColors.warning;
      default:         return AppColors.error;
    }
  }

  @override
  Widget build(BuildContext context) {
    final karigarLabel = worker.karigarId != null
        ? 'KRG-${worker.karigarId!.toString().padLeft(4, '0')}'
        : '—';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push(
            '/manufacturing/polish/karigar/add',
            extra: worker,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 24,
                  backgroundColor:
                      AppColors.stagePolish.withValues(alpha: 0.12),
                  child: Text(
                    worker.name[0].toUpperCase(),
                    style: TextStyle(
                        color: AppColors.stagePolish,
                        fontWeight: FontWeight.bold,
                        fontSize: 20),
                  ),
                ),
                const SizedBox(width: 14),
                // Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(worker.name,
                                style: AppTextStyles.titleMedium),
                          ),
                          // Status badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              worker.statusLabel.toUpperCase(),
                              style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: _statusColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(karigarLabel,
                              style: AppTextStyles.bodySmall
                                  .copyWith(color: AppColors.stagePolish)),
                          const SizedBox(width: 10),
                          Text('₹${worker.rate.toString()}/set',
                              style: AppTextStyles.bodySmall),
                        ],
                      ),
                      if (worker.contact != null &&
                          worker.contact!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(worker.contact!,
                            style: AppTextStyles.bodySmall),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 14, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
