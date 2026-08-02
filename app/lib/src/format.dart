/// Small date helpers.
///
/// Hand-rolled rather than adding `intl`. The prototype is English-only and
/// this is twenty lines; pulling in a localisation stack to print "Wed 29 Jul"
/// would be reaching.
library;

const List<String> _weekdays = [
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "Wed 29 Jul"
String formatDay(DateTime dt) {
  final local = dt.toLocal();
  return '${_weekdays[local.weekday - 1]} ${local.day} ${_months[local.month - 1]}';
}

/// "07:00"
String formatTime(DateTime dt) {
  final local = dt.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:'
      '${local.minute.toString().padLeft(2, '0')}';
}

/// "Wed 29 Jul, 07:00"
String formatDayTime(DateTime dt) => '${formatDay(dt)}, ${formatTime(dt)}';

/// "Sunday 11:59pm" — for the rules line.
///
/// The window is half-open, so the last instant an entry is accepted is one
/// minute before the boundary. Printing the boundary itself would tell the
/// athlete they have a minute they do not have.
String formatDeadline(DateTime deadline) {
  final local = deadline.toLocal().subtract(const Duration(minutes: 1));
  const names = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  final hour24 = local.hour;
  final suffix = hour24 < 12 ? 'am' : 'pm';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final minute = local.minute.toString().padLeft(2, '0');

  return '${names[local.weekday - 1]} $hour12:$minute$suffix';
}

/// "2D 14H" — the Challenge screen countdown, set as in the design.
///
/// Two units only. A deadline three days out does not need seconds, and a
/// figure that reflows every tick is noise.
String formatCountdown(Duration d) {
  if (d <= Duration.zero) return 'CLOSED';
  final days = d.inDays;
  final hours = d.inHours.remainder(24);
  final minutes = d.inMinutes.remainder(60);
  final seconds = d.inSeconds.remainder(60);

  if (days > 0) return '${days}D ${hours}H';
  if (hours > 0) return '${hours}H ${minutes}M';
  return '${minutes}M ${seconds}S';
}

/// "3 hours ago", "just now"
String formatRelative(DateTime then, DateTime now) {
  final delta = now.toUtc().difference(then.toUtc());
  if (delta.inMinutes < 1) return 'just now';
  if (delta.inMinutes < 60) return '${delta.inMinutes}m ago';
  if (delta.inHours < 24) return '${delta.inHours}h ago';
  return '${delta.inDays}d ago';
}
