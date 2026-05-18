import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/worker_model.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/loading_widget.dart';
import '../providers/workers_provider.dart';

class WorkersListScreen extends ConsumerWidget {
  const WorkersListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workersAsync = ref.watch(workersProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          'Karigar',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.w700,
            fontSize: 24,
            letterSpacing: -0.5,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/manufacturing/workers/add'),
        backgroundColor: AppColors.primary,
        icon: const Icon(Icons.person_add_rounded, color: Colors.white),
        label: const Text(
          'Add Karigar',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: workersAsync.when(
        data: (workers) {
          if (workers.isEmpty) {
            return EmptyStateWidget(
              title: 'No Karigar Found',
              subtitle: 'Add a karigar to start tracking work.',
              icon: Icons.people_outline,
              actionLabel: 'Add Karigar',
              onAction: () => context.push('/manufacturing/workers/add'),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(workersProvider),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
              itemCount: workers.length,
              itemBuilder: (context, index) {
                return _KarigarCard(worker: workers[index]);
              },
            ),
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(16.0),
          child: ShimmerLoading(itemCount: 5),
        ),
        error: (error, stack) => Center(
          child: Text('Error: $error'),
        ),
      ),
    );
  }
}

class _KarigarCard extends StatelessWidget {
  final WorkerModel worker;
  const _KarigarCard({required this.worker});

  Color get _statusColor {
    switch (worker.status) {
      case 'active':
        return const Color(0xFF10B981);
      case 'vacation':
        return const Color(0xFFF59E0B);
      case 'fired':
        return const Color(0xFFEF4444);
      default:
        return Colors.grey;
    }
  }

  IconData get _statusIcon {
    switch (worker.status) {
      case 'active':
        return Icons.check_circle_rounded;
      case 'vacation':
        return Icons.beach_access_rounded;
      case 'fired':
        return Icons.cancel_rounded;
      default:
        return Icons.circle;
    }
  }

  @override
  Widget build(BuildContext context) {
    final karigarLabel = worker.karigarId != null
        ? 'KRG-${worker.karigarId!.toString().padLeft(4, '0')}'
        : '—';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            context.push('/manufacturing/workers/add', extra: worker);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDE9FE),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      worker.name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF7C3AED),
                      ),
                    ),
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
                            child: Text(
                              worker.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          // Status badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _statusColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(_statusIcon,
                                    size: 12, color: _statusColor),
                                const SizedBox(width: 4),
                                Text(
                                  worker.statusLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: _statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text(
                            karigarLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.blue,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Text(
                            '₹',
                            style: TextStyle(
                                fontSize: 12, color: Colors.black45),
                          ),
                          Text(
                            '${worker.rate} / kg',
                            style: AppTextStyles.bodySmall.copyWith(
                                color: Colors.black54),
                          ),
                        ],
                      ),
                      if (worker.contact != null &&
                          worker.contact!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          worker.contact!,
                          style: AppTextStyles.bodySmall
                              .copyWith(color: Colors.black45),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 14, color: Colors.black26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
