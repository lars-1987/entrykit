import 'package:entry_core/entry_core.dart';

import 'workout_source.dart';

/// Which situation the fake is standing in for.
///
/// The Product Spec lists seven states that must be built, on the grounds that
/// they are where demos die. Making them selectable at runtime means they can
/// actually be walked through rather than described.
enum FakeScenario {
  /// The full fixture set: clean runs, flagged runs, rejected runs.
  healthy('Healthy', 'The full fixture set'),

  /// Access granted, but nothing recorded inside the window.
  empty('No workouts', 'Access granted, window empty'),

  /// The athlete said no.
  permissionDenied('Permission denied', 'Athlete declined the Health prompt'),

  /// Some types granted, some not. Both platforms allow this and neither
  /// tells you cleanly.
  partialGrant('Partial grant', 'Running granted, other types withheld'),

  /// Android below 14 without the Health Connect APK.
  notInstalled('Health Connect missing', 'Store not installed on this device'),

  /// Nothing here can be submitted without a human. Useful for looking at the
  /// review path on its own.
  allFlagged('All flagged', 'Every workout needs review');

  const FakeScenario(this.label, this.description);

  final String label;
  final String description;
}

/// A [WorkoutSource] backed by fixtures rather than a platform Health store.
///
/// Deterministic by construction — no random seed, because there is no
/// randomness. Device Testing asks for a fixed seed so screenshots and the
/// demo are reproducible; hardcoded fixtures are the stronger version of that.
///
/// Workouts are placed at whole-day offsets from local midnight today, with
/// margin, so they land predictably inside or outside a 7-day window ending
/// tomorrow. See [outsideWindowOffsetDays].
class FakeWorkoutSource implements WorkoutSource {
  FakeWorkoutSource({
    required this.now,
    this.scenario = FakeScenario.healthy,
    this.latency = const Duration(milliseconds: 550),
  });

  /// Reference clock. Injected so the fixtures and the tests agree.
  final DateTime now;

  final FakeScenario scenario;

  /// Simulated read latency, so the loading state is visible rather than
  /// theoretical.
  final Duration latency;

  /// The out-of-window fixture sits this far back. Comfortably outside a
  /// 7-day window so the boundary is never in question.
  static const int outsideWindowOffsetDays = 9;

  AccessStatus _status = AccessStatus.notDetermined;

  @override
  String get displayName => 'Apple Health';

  @override
  Future<SourceAvailability> availability() async {
    await _wait();
    return scenario == FakeScenario.notInstalled
        ? SourceAvailability.notInstalled
        : SourceAvailability.available;
  }

  @override
  Future<bool> requestAccess(Set<ActivityType> types) async {
    await _wait();
    _status = switch (scenario) {
      FakeScenario.permissionDenied => AccessStatus.denied,
      FakeScenario.partialGrant => AccessStatus.partiallyGranted,
      FakeScenario.notInstalled => AccessStatus.notDetermined,
      _ => AccessStatus.granted,
    };
    return _status == AccessStatus.granted ||
        _status == AccessStatus.partiallyGranted;
  }

  @override
  Future<AccessStatus> accessStatus() async => _status;

  @override
  Future<List<Workout>> workoutsBetween(DateTime from, DateTime to) async {
    if (scenario == FakeScenario.notInstalled) {
      throw const WorkoutSourceUnavailableException(
        SourceAvailability.notInstalled,
        'Health Connect is not installed on this device.',
      );
    }
    if (_status == AccessStatus.denied || _status == AccessStatus.notDetermined) {
      throw const WorkoutAccessDeniedException(
        'Workout access has not been granted.',
      );
    }

    await _wait();

    if (scenario == FakeScenario.empty) return const [];

    final all = scenario == FakeScenario.allFlagged ? _flaggedFixtures() : _fixtures();

    // Honour the range. The caller queries wider than the challenge window on
    // purpose, so the Submit screen has an out-of-window run to dim — see the
    // note on [outsideWindowOffsetDays].
    final fromUtc = from.toUtc();
    final toUtc = to.toUtc();
    return all
        .where((w) => !w.start.isBefore(fromUtc) && w.start.isBefore(toUtc))
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
  }

  Future<void> _wait() =>
      latency == Duration.zero ? Future.value() : Future.delayed(latency);

  /// Local midnight today. Fixtures hang off this.
  DateTime get _anchor => DateTime(now.year, now.month, now.day);

  DateTime _at(int daysAgo, int hour, [int minute = 0]) =>
      _anchor.subtract(Duration(days: daysAgo)).add(Duration(hours: hour, minutes: minute));

  Workout _build({
    required String id,
    required DateTime start,
    required Duration duration,
    required double km,
    ActivityType type = ActivityType.running,
    String sourceName = 'Strava',
    String? sourceBundleId = 'com.strava.stravaride',
    String? deviceName = 'Apple Watch Series 9',
    String? deviceId = 'AW-9-8891',
    bool manual = false,
    bool hasRoute = true,
    int? routePoints = 1284,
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
          routePointCount: hasRoute ? routePoints : null,
        ),
      );

  /// The fixture list from Device Testing, one per case.
  List<Workout> _fixtures() => [
        // Clean. Passes every rule.
        _build(
          id: 'fake-5k',
          start: _at(2, 7),
          duration: const Duration(minutes: 28),
          km: 5.02,
        ),

        // The athlete's best legitimate effort — leaderboard material.
        _build(
          id: 'fake-half',
          start: _at(4, 6, 30),
          duration: const Duration(hours: 1, minutes: 52),
          km: 21.1,
        ),

        // Unrecognised tracker. Flags for review, does not block.
        _build(
          id: 'fake-unknown-source',
          start: _at(5, 17),
          duration: const Duration(hours: 1, minutes: 5),
          km: 12.0,
          sourceName: 'RunTracker Pro',
          sourceBundleId: 'com.example.runtracker',
          deviceName: 'Pixel 9',
          deviceId: 'PX-9-4410',
        ),

        // Treadmill. No route, and no route is expected.
        _build(
          id: 'fake-indoor',
          start: _at(3, 18),
          duration: const Duration(minutes: 50),
          km: 8.0,
          type: ActivityType.indoorRunning,
          deviceName: 'iPhone 16 Pro',
          deviceId: 'IP-16P-2213',
          hasRoute: false,
        ),

        // Outdoor run with no route. ADR-005 signal 3.
        _build(
          id: 'fake-no-route',
          start: _at(6, 6),
          duration: const Duration(minutes: 40),
          km: 6.0,
          hasRoute: false,
        ),

        // Hand-typed marathon. ADR-005 signal 1, dies on metadata alone.
        _build(
          id: 'fake-manual',
          start: _at(1, 8),
          duration: const Duration(hours: 3, minutes: 40),
          km: 42.2,
          sourceName: 'Health',
          sourceBundleId: 'com.apple.health',
          deviceName: null,
          deviceId: null,
          manual: true,
          hasRoute: false,
        ),

        // Same run, recorded twice by the same app. Both need a human.
        _build(
          id: 'fake-dupe-a',
          start: _at(3, 7),
          duration: const Duration(minutes: 47),
          km: 9.0,
        ),
        _build(
          id: 'fake-dupe-b',
          start: _at(3, 7, 3),
          duration: const Duration(minutes: 45),
          km: 9.0,
        ),

        // Outside the window. Must be shown, dimmed, with the reason.
        _build(
          id: 'fake-outside-window',
          start: _at(outsideWindowOffsetDays, 7),
          duration: const Duration(minutes: 55),
          km: 10.0,
        ),
      ];

  /// Everything here trips a flag but nothing fails, so the review path can be
  /// looked at on its own.
  List<Workout> _flaggedFixtures() => [
        _build(
          id: 'fake-flag-unknown',
          start: _at(2, 7),
          duration: const Duration(minutes: 44),
          km: 8.4,
          sourceName: 'RunTracker Pro',
          sourceBundleId: 'com.example.runtracker',
        ),
        _build(
          id: 'fake-flag-no-route',
          start: _at(3, 6, 30),
          duration: const Duration(minutes: 62),
          km: 11.2,
          hasRoute: false,
        ),
        _build(
          id: 'fake-flag-no-device',
          start: _at(5, 19),
          duration: const Duration(minutes: 35),
          km: 6.1,
          sourceName: 'RunTracker Pro',
          sourceBundleId: 'com.example.runtracker',
          deviceName: null,
          deviceId: null,
        ),
      ];
}
