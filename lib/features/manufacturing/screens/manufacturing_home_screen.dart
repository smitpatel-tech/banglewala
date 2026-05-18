import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ManufacturingHomeScreen extends StatelessWidget {
  const ManufacturingHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA), // Clean, light background
      appBar: AppBar(
        title: const Text(
          'Manufacturing',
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
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          physics: const BouncingScrollPhysics(),
          children: [
            const Text(
              'Production Stages',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 20),
            _buildOptionCard(
              context,
              title: 'Metal Purchase',
              subtitle: 'Manage raw metal inventory & purchase',
              icon: Icons.inventory_rounded,
              color: const Color(0xFFE3F2FD), // Light blue
              iconColor: Colors.blue.shade700,
              route: '/manufacturing/metal-purchase',
            ),
            _buildOptionCard(
              context,
              title: 'Raw Bangles',
              subtitle: 'Stage 1: Shape, size and base structure',
              icon: Icons.lens_blur_rounded,
              color: const Color(0xFFF3E5F5), // Light purple
              iconColor: Colors.purple.shade700,
              route: '/manufacturing/raw-bangles',
            ),
            _buildOptionCard(
              context,
              title: 'Polish',
              subtitle: 'Stage 2: Surface finishing and cleaning',
              icon: Icons.auto_awesome_rounded,
              color: const Color(0xFFE8F5E9), // Light green
              iconColor: Colors.green.shade700,
              route: '/manufacturing/polish',
            ),
            _buildOptionCard(
              context,
              title: 'Gold',
              subtitle: 'Stage 3: Gold application & plating',
              icon: Icons.workspace_premium_rounded,
              color: const Color(0xFFFFF3E0), // Light orange
              iconColor: Colors.orange.shade800,
              route: '/manufacturing/gold',
            ),
            _buildOptionCard(
              context,
              title: 'Mena',
              subtitle: 'Stage 4: Enamel work and detailing',
              icon: Icons.format_paint_rounded,
              color: const Color(0xFFFFEBEE), // Light red
              iconColor: Colors.red.shade700,
              route: '/manufacturing/mena',
            ),
            _buildOptionCard(
              context,
              title: 'Packaging',
              subtitle: 'Final stage: Quality check & dispatch',
              icon: Icons.local_shipping_rounded,
              color: const Color(0xFFE0F7FA), // Light cyan
              iconColor: Colors.cyan.shade800,
              route: '/manufacturing/packaging',
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color iconColor,
    required String route,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            context.push(route);
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black54,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.arrow_forward_ios_rounded,
                    color: Colors.grey.shade600,
                    size: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
