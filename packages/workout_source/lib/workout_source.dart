/// The [WorkoutSource] contract and its implementations.
///
/// Interface first, HealthKit second. Strava, Garmin and COROS are future
/// implementations of this same contract — additive rather than invasive.
/// See ADR-003.
library;

export 'src/fake_workout_source.dart';
export 'src/workout_source.dart';
