import '../formatting.dart';
import 'activity_type.dart';
import 'distance.dart';
import 'provenance.dart';

/// A single recorded workout, as read from a [WorkoutSource].
///
/// Timestamps are normalised to UTC on construction. The platform hands back
/// local wall-clock times, and a challenge window compared against unnormalised
/// local times is the "run spanning midnight" bug in Device Testing.
final class Workout {
  Workout({
    required this.id,
    required this.type,
    required DateTime start,
    required DateTime end,
    required this.distance,
    required this.provenance,
  })  : start = start.toUtc(),
        end = end.toUtc();

  /// Stable identifier from the source store (`HKSample.uuid` / HC record id).
  final String id;

  final ActivityType type;

  /// Sample bounds, unedited, in UTC.
  final DateTime start;
  final DateTime end;

  final Distance distance;

  final Provenance provenance;

  Duration get duration => end.difference(start);

  /// Time per kilometre, or null for a zero-distance workout.
  Duration? get pace => paceFor(distance, duration);

  /// Average speed in km/h. Used by the plausibility check — ADR-005 signal 7,
  /// vehicle-assisted "runs".
  double get averageSpeedKmh {
    final hours = duration.inMilliseconds / Duration.millisecondsPerHour;
    if (hours <= 0) return 0;
    return distance.kilometres / hours;
  }

  /// Whether this workout's time range overlaps [other]'s.
  ///
  /// The duplicate check is "same source + overlapping window" rather than
  /// identical bounds, because two exports of one run rarely agree to the
  /// second.
  bool overlaps(Workout other) =>
      start.isBefore(other.end) && other.start.isBefore(end);

  @override
  String toString() => 'Workout($id, ${type.label}, ${distance.formatted})';
}
