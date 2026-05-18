import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';

class BillingHomeScreen extends StatelessWidget {
  const BillingHomeScreen({super.key});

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
                color: AppColors.successLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.receipt_long_outlined,
                  size: 40, color: AppColors.success),
            ),
            const SizedBox(height: 16),
            Text('Billing', style: AppTextStyles.headlineMedium),
            const SizedBox(height: 8),
            Text('GST Invoices — Owner only',
                style: AppTextStyles.bodySmall),
          ],
        ),
      ),
    );
  }
}
