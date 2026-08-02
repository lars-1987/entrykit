import 'package:entry_core/entry_core.dart';
import 'package:test/test.dart';
import 'package:workout_source/workout_source.dart';

void main() {
  final now = DateTime(2026, 8, 3, 9);
  final anchor = DateTime(now.year, now.month, now.day);
  final windowStart = anchor.subtract(const Duration(days: 6));
  final windowEnd = anchor.add(const Duration(days: 1));

  // The app queries wider than the challenge window so out-of-window runs can
  // be shown dimmed rather than silently dropped.
  final queryFrom = windowStart.subtract(const Duration(days: 14));

  FakeWorkoutSource source(FakeScenario scenario) => FakeWorkoutSource(
        now: now,
        scenario: scenario,
        latency: Duration.zero,
      );

  Future<List<Workout>> read(FakeWorkoutSource s) async {
    await s.requestAccess({ActivityType.running});
    return s.workoutsBetween(queryFrom, windowEnd);
  }

  group('access', () {
    test('reading before requesting access throws', () {
      expect(
        () => source(FakeScenario.healthy).workoutsBetween(queryFrom, windowEnd),
        throwsA(isA<WorkoutAccessDeniedException>()),
      );
    });

    test('a denied grant keeps reads blocked', () async {
      final s = source(FakeScenario.permissionDenied);
      final granted = await s.requestAccess({ActivityType.running});

      expect(granted, isFalse);
      expect(await s.accessStatus(), AccessStatus.denied);
      expect(
        () => s.workoutsBetween(queryFrom, windowEnd),
        throwsA(isA<WorkoutAccessDeniedException>()),
      );
    });

    test('a partial grant is usable but reports itself as partial', () async {
      final s = source(FakeScenario.partialGrant);
      final granted = await s.requestAccess({ActivityType.running});

      expect(granted, isTrue);
      expect(await s.accessStatus(), AccessStatus.partiallyGranted);
      expect(await s.workoutsBetween(queryFrom, windowEnd), isNotEmpty);
    });

    test('a missing store reports notInstalled and throws on read', () async {
      final s = source(FakeScenario.notInstalled);

      expect(await s.availability(), SourceAvailability.notInstalled);
      expect(
        () => s.workoutsBetween(queryFrom, windowEnd),
        throwsA(isA<WorkoutSourceUnavailableException>()),
      );
    });
  });

  group('range filtering', () {
    test('honours the requested range', () async {
      final s = source(FakeScenario.healthy);
      await s.requestAccess({ActivityType.running});

      final inWindowOnly = await s.workoutsBetween(windowStart, windowEnd);
      final ids = inWindowOnly.map((w) => w.id);

      expect(ids, isNot(contains('fake-outside-window')));
      expect(ids, contains('fake-5k'));
    });

    test('a wider query surfaces the out-of-window run', () async {
      final workouts = await read(source(FakeScenario.healthy));
      expect(workouts.map((w) => w.id), contains('fake-outside-window'));
    });

    test('returns newest first', () async {
      final workouts = await read(source(FakeScenario.healthy));
      for (var i = 1; i < workouts.length; i++) {
        expect(
          workouts[i - 1].start.isAfter(workouts[i].start),
          isTrue,
          reason: 'not descending at index $i',
        );
      }
    });

    test('the empty scenario returns nothing', () async {
      expect(await read(source(FakeScenario.empty)), isEmpty);
    });
  });

  group('fixtures produce the verdicts they are meant to', () {
    late List<Workout> workouts;
    late Challenge challenge;
    late EntryEvaluator evaluator;

    setUp(() async {
      workouts = await read(source(FakeScenario.healthy));
      challenge = Challenge(
        id: 'longest-run',
        name: 'Longest Run',
        prize: '£500',
        acceptedActivityTypes: const {ActivityType.running, ActivityType.indoorRunning},
        windowStart: windowStart,
        windowEnd: windowEnd,
        submissionDeadline: windowEnd,
        trustedSourceBundleIds: const {'com.strava.stravaride', 'com.apple.health'},
      );
      evaluator = EntryEvaluator.standard(now: now, corpus: workouts);
    });

    Verdict verdictOf(String id) =>
        evaluator.evaluate(workouts.firstWhere((w) => w.id == id), challenge).verdict;

    test('the clean run passes', () => expect(verdictOf('fake-5k'), Verdict.pass));

    test('the half marathon passes', () => expect(verdictOf('fake-half'), Verdict.pass));

    test('the treadmill run passes — no route is expected indoors', () {
      expect(verdictOf('fake-indoor'), Verdict.pass);
    });

    test('the unknown tracker flags', () {
      expect(verdictOf('fake-unknown-source'), Verdict.flag);
    });

    test('the outdoor run with no route flags', () {
      expect(verdictOf('fake-no-route'), Verdict.flag);
    });

    test('the hand-typed marathon fails', () {
      expect(verdictOf('fake-manual'), Verdict.fail);
    });

    test('both halves of the duplicate pair fail', () {
      expect(verdictOf('fake-dupe-a'), Verdict.fail);
      expect(verdictOf('fake-dupe-b'), Verdict.fail);
    });

    test('the out-of-window run fails', () {
      expect(verdictOf('fake-outside-window'), Verdict.fail);
    });

    test('every one of the three verdicts is represented', () {
      // If a refactor ever collapses the fixture set to one verdict, the demo
      // stops making its own argument.
      final verdicts = workouts.map((w) => verdictOf(w.id)).toSet();
      expect(verdicts, containsAll(<Verdict>[Verdict.pass, Verdict.flag, Verdict.fail]));
    });
  });

  group('allFlagged scenario', () {
    test('every workout needs review, none is blocked', () async {
      final workouts = await read(source(FakeScenario.allFlagged));
      final challenge = Challenge(
        id: 'longest-run',
        name: 'Longest Run',
        prize: '£500',
        acceptedActivityTypes: const {ActivityType.running, ActivityType.indoorRunning},
        windowStart: windowStart,
        windowEnd: windowEnd,
        submissionDeadline: windowEnd,
        trustedSourceBundleIds: const {'com.strava.stravaride', 'com.apple.health'},
      );
      final evaluator = EntryEvaluator.standard(now: now, corpus: workouts);

      expect(workouts, isNotEmpty);
      for (final w in workouts) {
        final result = evaluator.evaluate(w, challenge);
        expect(result.verdict, Verdict.flag, reason: w.id);
        expect(result.canSubmit, isTrue, reason: w.id);
      }
    });
  });
}
