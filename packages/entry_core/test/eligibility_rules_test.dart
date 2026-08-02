import 'package:entry_core/entry_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('WithinWindowRule', () {
    const rule = WithinWindowRule();

    test('passes a run started inside the window', () {
      final result = rule.evaluate(cleanRun5k(), challenge());
      expect(result.verdict, Verdict.pass);
    });

    test('fails a run started before the window opened', () {
      final result = rule.evaluate(outsideWindowRun(), challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.explanation, contains('before the window opened'));
      expect(result.dimReason, 'Outside window');
    });

    test('fails a run started after the window closed', () {
      final late = buildWorkout(
        id: 'w-late',
        start: DateTime.utc(2026, 8, 3, 1),
        duration: const Duration(minutes: 30),
        km: 5,
      );
      final result = rule.evaluate(late, challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.explanation, contains('after the window closed'));
    });

    test(
      'accepts a run that starts inside the window and finishes outside it',
      () {
        // The midnight case. Window membership is decided by start, so a run
        // beginning at 23:50 on the final night counts even though it ends
        // after the window closed. Requiring full containment would
        // disqualify an athlete for finishing.
        final run = midnightRun();
        expect(run.start.isBefore(windowEnd), isTrue);
        expect(run.end.isAfter(windowEnd), isTrue);

        expect(rule.evaluate(run, challenge()).verdict, Verdict.pass);
      },
    );

    test('window boundaries are half-open: start inclusive, end exclusive', () {
      final atOpen = buildWorkout(
        id: 'w-open',
        start: windowStart,
        duration: const Duration(minutes: 30),
        km: 5,
      );
      final atClose = buildWorkout(
        id: 'w-close',
        start: windowEnd,
        duration: const Duration(minutes: 30),
        km: 5,
      );

      expect(rule.evaluate(atOpen, challenge()).verdict, Verdict.pass);
      expect(rule.evaluate(atClose, challenge()).verdict, Verdict.fail);
    });

    test('is unaffected by the local timezone of the input', () {
      // Same instant, expressed as a local DateTime rather than UTC.
      final asLocal = DateTime.utc(2026, 7, 29, 7).toLocal();
      final run = buildWorkout(
        id: 'w-local',
        start: asLocal,
        duration: const Duration(minutes: 28),
        km: 5,
      );
      expect(rule.evaluate(run, challenge()).verdict, Verdict.pass);
    });
  });

  group('MatchingActivityRule', () {
    const rule = MatchingActivityRule();

    test('passes an accepted activity type', () {
      expect(rule.evaluate(cleanRun5k(), challenge()).verdict, Verdict.pass);
    });

    test('fails an activity the challenge does not accept', () {
      final ride = buildWorkout(
        id: 'w-ride',
        start: DateTime.utc(2026, 7, 29, 7),
        duration: const Duration(hours: 1),
        km: 30,
        type: ActivityType.cycling,
      );
      final result = rule.evaluate(ride, challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'Wrong activity');
    });

    test('a challenge can narrow to outdoor running only', () {
      final outdoorOnly = challenge(accepted: {ActivityType.running});
      expect(rule.evaluate(indoorRun(), outdoorOnly).verdict, Verdict.fail);
      expect(rule.evaluate(cleanRun5k(), outdoorOnly).verdict, Verdict.pass);
    });
  });

  group('MinimumDistanceRule', () {
    const rule = MinimumDistanceRule();

    test('passes when the challenge sets no minimum', () {
      expect(rule.evaluate(cleanRun5k(), challenge()).verdict, Verdict.pass);
    });

    test('fails a run below the minimum', () {
      final c = challenge(minimumDistance: const Distance.kilometres(10));
      final result = rule.evaluate(cleanRun5k(), c);
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'Too short');
    });

    test('a run exactly at the minimum passes', () {
      final c = challenge(minimumDistance: const Distance.kilometres(5));
      expect(rule.evaluate(cleanRun5k(), c).verdict, Verdict.pass);
    });
  });
}
