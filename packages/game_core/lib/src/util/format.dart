/// Formats seconds as `m:ss`, or `h:mm:ss` past an hour.
String formatDuration(int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = (totalSeconds % 60).toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$s';
  return '$m:$s';
}

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "November" for month 11.
String monthName(int month) => _months[month - 1];

/// "Tuesday" for a date that falls on one.
String weekdayName(DateTime d) => _weekdays[d.weekday - 1];

/// "Nov 24"
String shortDate(DateTime d) =>
    '${monthName(d.month).substring(0, 3)} ${d.day}';

/// "Tuesday, Nov 24"
String longDate(DateTime d) => '${weekdayName(d)}, ${shortDate(d)}';

/// "1 day", "2 days".
String dayCount(int days) => days == 1 ? '1 day' : '$days days';
