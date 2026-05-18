import 'package:intl/intl.dart';

/// Date formatting utilities — Indian standard dd/MM/yyyy.
class DateFormatter {
  DateFormatter._();

  static final _dateFormat = DateFormat('dd/MM/yyyy');
  static final _monthYearFormat = DateFormat('MMMM yyyy');
  static final _shortMonthFormat = DateFormat('MMM yyyy');
  static final _dayMonthFormat = DateFormat('dd MMM');

  /// 16/05/2025
  static String format(DateTime? date) {
    if (date == null) return '—';
    return _dateFormat.format(date);
  }

  /// 16/05/2025 from a date string (yyyy-MM-dd)
  static String formatString(String? dateStr) {
    if (dateStr == null || dateStr.isEmpty) return '—';
    try {
      return _dateFormat.format(DateTime.parse(dateStr));
    } catch (_) {
      return dateStr;
    }
  }

  /// May 2025
  static String formatMonthYear(DateTime date) =>
      _monthYearFormat.format(date);

  /// May 2025 from 'YYYY-MM' string
  static String formatMonthYearStr(String monthYear) {
    try {
      final parts = monthYear.split('-');
      final dt = DateTime(int.parse(parts[0]), int.parse(parts[1]));
      return _monthYearFormat.format(dt);
    } catch (_) {
      return monthYear;
    }
  }

  /// May 25
  static String formatShort(DateTime date) => _shortMonthFormat.format(date);

  /// 16 May
  static String formatDayMonth(DateTime date) => _dayMonthFormat.format(date);

  /// Returns 'YYYY-MM' string for current month
  static String currentMonthYear() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  /// Parses 'YYYY-MM' into DateTime (first of that month)
  static DateTime parseMonthYear(String monthYear) {
    final parts = monthYear.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }

  /// Today as 'yyyy-MM-dd'
  static String todayIso() {
    final now = DateTime.now();
    return DateFormat('yyyy-MM-dd').format(now);
  }
}
