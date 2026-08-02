import 'package:entry_core/entry_core.dart';

/// Shared test data.
///
/// Every timestamp is UTC so the suite gives the same answer on a machine in
/// Sydney and a CI runner in us-east-1. The fixtures mirror the list in
/// Device Testing, one for one.

final DateTime windowStart = DateTime.utc(2026, 7, 27);
final DateTime windowEnd = DateTime.utc(2026, 8, 3);
final DateTime deadline = DateTime.utc(2026, 8, 3, 12);

/// Fixed "now" for the suite: inside the submission window, after every
/// fixture workout has finished.
final DateTime now = DateTime.utc(2026, 8, 3, 6);

const String stravaBundle = 'com.strava.stravaride';
const String appleHealthBundle = 'com.apple.health';

Challenge challenge({
  bool routeRequired = false,
  bool manualEntryAllowed = false,
  Distance? minimumDistance,
  Set<ActivityType>? accepted,
  Set<String>? trusted,
}) =>
    Challenge(
      id: 'longest-run-w31',
      name: 'Longest Run',
      prize: '£500',
      acceptedActivityTypes: accepted ?? {ActivityType.running, ActivityType.indoorRunning},
      windowStart: windowStart,
      windowEnd: windowEnd,
      submissionDeadline: deadline,
      minimumDistance: minimumDistance,
      routeRequired: routeRequired,
      manualEntryAllowed: manualEntryAllowed,
      trustedSourceBundleIds: trusted ?? const {stravaBundle, appleHealthBundle},
      ruleLines: const [
        'Longest single run wins.',
        'Run must start inside the 7-day window.',
        'Recorded workouts only — no manual entries.',
      ],
    );

Workout buildWorkout({
  required String id,
  required DateTime start,
  required Duration duration,
  required double km,
  ActivityType type = ActivityType.running,
  String sourceName = 'Strava',
  String? sourceBundleId = stravaBundle,
  String? deviceName = 'Apple Watch Series 9',
  String? deviceId = 'watch-aaa-111',
  bool manual = false,
  bool hasRoute = true,
  int? routePointCount = 1284,
}) =>
    Workout(
      id: id,
      type: type,
      start: start,
      end: start.add(duration),
      distance: Distance.kilometres(km),
      provenance: Provenance(
        sourceName: sourceName,
        sourceBundleId: sourceBundleId,
        deviceName: deviceName,
        deviceId: deviceId,
        wasManuallyEntered: manual,
        hasRoute: hasRoute,
        routePointCount: hasRoute ? routePointCount : null,
      ),
    );

/// A clean 5 km inside the window. Everything about this should pass.
Workout cleanRun5k() => buildWorkout(
      id: 'w-5k',
      start: DateTime.utc(2026, 7, 29, 7),
      duration: const Duration(minutes: 28),
      km: 5,
    );

/// The leaderboard-topping entry.
Workout epicRun42k() => buildWorkout(
      id: 'w-42k',
      start: DateTime.utc(2026, 7, 31, 6),
      duration: const Duration(hours: 4, minutes: 30),
      km: 42.2,
    );

/// Started a week before the window opened. Must be excluded.
Workout outsideWindowRun() => buildWorkout(
      id: 'w-outside',
      start: DateTime.utc(2026, 7, 20, 7),
      duration: const Duration(minutes: 55),
      km: 10,
    );

/// Starts 23:50 on the final night and finishes after the window closes.
/// Timezone bug bait — this one is eligible, and the suite should say so.
Workout midnightRun() => buildWorkout(
      id: 'w-midnight',
      start: DateTime.utc(2026, 8, 2, 23, 50),
      duration: const Duration(minutes: 45),
      km: 7.5,
    );

/// Same source, overlapping window as [cleanRun5k].
Workout duplicateOf5k() => buildWorkout(
      id: 'w-5k-again',
      start: DateTime.utc(2026, 7, 29, 7, 5),
      duration: const Duration(minutes: 25),
      km: 5,
    );

/// A hand-typed marathon. ADR-005 signal 1.
Workout manuallyEnteredRun() => buildWorkout(
      id: 'w-manual',
      start: DateTime.utc(2026, 7, 30, 8),
      duration: const Duration(hours: 3, minutes: 40),
      km: 42,
      sourceName: 'Health',
      sourceBundleId: appleHealthBundle,
      deviceName: null,
      deviceId: null,
      manual: true,
      hasRoute: false,
    );

/// Treadmill. No route, and that is fine.
Workout indoorRun() => buildWorkout(
      id: 'w-indoor',
      start: DateTime.utc(2026, 7, 28, 18),
      duration: const Duration(minutes: 50),
      km: 8,
      type: ActivityType.indoorRunning,
      deviceName: 'iPhone 16 Pro',
      hasRoute: false,
    );

/// An outdoor run with no route. Not disqualifying, but worth a human look.
Workout outdoorRunNoRoute() => buildWorkout(
      id: 'w-no-route',
      start: DateTime.utc(2026, 7, 28, 6),
      duration: const Duration(minutes: 40),
      km: 6,
      hasRoute: false,
    );

/// A tracker the organiser does not recognise.
Workout unknownSourceRun() => buildWorkout(
      id: 'w-unknown-source',
      start: DateTime.utc(2026, 7, 30, 17),
      duration: const Duration(minutes: 35),
      km: 6.5,
      sourceName: 'RunTracker Pro',
      sourceBundleId: 'com.example.runtracker',
    );

/// 60 km in 90 minutes. Someone drove. ADR-005 signal 7.
Workout vehicleAssistedRun() => buildWorkout(
      id: 'w-vehicle',
      start: DateTime.utc(2026, 7, 30, 12),
      duration: const Duration(minutes: 90),
      km: 60,
    );

/// Device clock pushed forward to fake an entry. ADR-005 signal 6.
Workout futureDatedRun() => buildWorkout(
      id: 'w-future',
      start: DateTime.utc(2026, 8, 3, 9),
      duration: const Duration(minutes: 30),
      km: 6,
    );
