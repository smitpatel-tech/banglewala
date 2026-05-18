import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';

class SettingsHomeScreen extends StatelessWidget {
  const SettingsHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.settings_outlined,
                  size: 40, color: AppColors.info),
            ),
            const SizedBox(height: 16),
            Text('Settings', style: AppTextStyles.headlineMedium),
            const SizedBox(height: 8),
            Text('Business profile & configuration',
                style: AppTextStyles.bodySmall),
          ],
        ),
      ),
    );
  }
}
