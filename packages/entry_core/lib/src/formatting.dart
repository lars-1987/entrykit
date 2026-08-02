import 'models/distance.dart';

/// Presentation helpers for the values this package produces.
///
/// They live here, in the domain package, because a pace is a domain unit and
/// every consumer would otherwise reimplement it. Date and calendar formatting
/// deliberately does not live here — that is locale work and belongs to the
/// UI. Clock times are the exception, being unambiguous everywhere.

/// Average pace over [distance] taken in [duration], as time per kilometre.
///
/// Returns null for a zero distance rather than dividing by zero, because a
/// zero-distance workout is a real thing a Health store will hand you.
Duration? paceFor(Distance distance, Duration duration) {
  if (distance.metres <= 0) return null;
  final secondsPerKm = duration.inSeconds / distance.kilometres;
  return Duration(seconds: secondsPerKm.round());
}

/// e.g. "5:32 /km"
String formatPace(Duration? pace) {
  if (pace == null) return '—';
  final minutes = pace.inMinutes;
  final seconds = pace.inSeconds.remainder(60);
  return '$minutes:${_two(seconds)} /km';
}

/// Clock-style elapsed time: "1:42:18" over an hour, "58:02" under it.
String formatDuration(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60);
  final seconds = d.inSeconds.remainder(60);

  return hours > 0
      ? '$hours:${_two(minutes)}:${_two(seconds)}'
      : '$minutes:${_two(seconds)}';
}

/// Time of day, 24-hour: "06:12".
String formatClock(DateTime dt) {
  final local = dt.toLocal();
  return '${_two(local.hour)}:${_two(local.minute)}';
}

String _two(int n) => n.toString().padLeft(2, '0');
