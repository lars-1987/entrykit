import 'activity_type.dart';
import 'distance.dart';

/// A challenge an athlete can submit an entry to.
///
/// The prototype hardcodes one instance (longest single run in a 7-day
/// window), but the rule-relevant configuration lives here rather than in the
/// rules themselves. That is ADR-005's consequence made concrete: "a treadmill
/// run is legitimate for some challenges and disqualifying for others" is a
/// field on the challenge, not a fork in a rule.
final class Challenge {
  Challenge({
    required this.id,
    required this.name,
    required this.prize,
    required this.acceptedActivityTypes,
    required DateTime windowStart,
    required DateTime windowEnd,
    required DateTime submissionDeadline,
    this.minimumDistance,
    this.routeRequired = false,
    this.manualEntryAllowed = false,
    this.trustedSourceBundleIds = const {},
    this.ruleLines = const [],
  })  : windowStart = windowStart.toUtc(),
        windowEnd = windowEnd.toUtc(),
        submissionDeadline = submissionDeadline.toUtc();

  final String id;
  final String name;

  /// Display string, e.g. "£500". Not modelled as money — this prototype does
  /// not touch payments.
  final String prize;

  final Set<ActivityType> acceptedActivityTypes;

  /// The window a workout must have *started* inside. UTC.
  final DateTime windowStart;
  final DateTime windowEnd;

  /// Entries close here, which may be later than [windowEnd].
  final DateTime submissionDeadline;

  final Distance? minimumDistance;

  /// When true, a workout with no GPS route fails rather than flags.
  final bool routeRequired;

  /// When true, hand-typed workouts are merely flagged for review instead of
  /// rejected. Off for anything with cash attached.
  final bool manualEntryAllowed;

  /// Source bundle ids the organiser recognises. An unrecognised source is not
  /// an accusation, it is a flag — hence a set of trusted ids rather than a
  /// blocklist.
  final Set<String> trustedSourceBundleIds;

  /// The three lines shown on the Challenge screen.
  final List<String> ruleLines;

  Duration timeRemaining(DateTime now) {
    final remaining = submissionDeadline.difference(now.toUtc());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool isClosed(DateTime now) => !now.toUtc().isBefore(submissionDeadline);

  /// Window membership is decided by the workout's *start*.
  ///
  /// A run that begins at 23:50 on the final night is a legitimate entry;
  /// requiring the whole workout to fall inside the window would disqualify it
  /// for finishing. This is the "run spanning midnight" case in Device Testing,
  /// and the answer needs to be a decision rather than an accident.
  bool containsStart(DateTime start) {
    final utc = start.toUtc();
    return !utc.isBefore(windowStart) && utc.isBefore(windowEnd);
  }
}
