import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../providers/metal_management_provider.dart';

class MonthFilterHeader extends ConsumerWidget {
  final String title;

  const MonthFilterHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filterMonth = ref.watch(metalPurchaseFilterMonthProvider);

    // Generate last 24 months for dropdown
    final now = DateTime.now();
    final months = List.generate(24, (i) {
      int year = now.year;
      int month = now.month - i;
      while (month <= 0) {
        month += 12;
        year -= 1;
      }
      return DateTime(year, month, 1);
    });

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.calendar_month_rounded, size: 18, color: Colors.black54),
                const SizedBox(width: 8),
                DropdownButtonHideUnderline(
                  child: DropdownButton<DateTime?>(
                    isDense: true,
                    icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.black54),
                    value: filterMonth,
                    style: const TextStyle(
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All Time'),
                      ),
                      ...months.map((d) {
                        return DropdownMenuItem(
                          value: d,
                          child: Text(DateFormat('MMMM yyyy').format(d)),
                        );
                      }),
                    ],
                    onChanged: (val) {
                      ref.read(metalPurchaseFilterMonthProvider.notifier).setMonth(val);
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
