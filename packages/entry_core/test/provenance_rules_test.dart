import 'package:entry_core/entry_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('ManualEntryRule — ADR-005 signal 1, the floor', () {
    const rule = ManualEntryRule();

    test('passes a recorded workout', () {
      final result = rule.evaluate(cleanRun5k(), challenge());
      expect(result.verdict, Verdict.pass);
      expect(result.explanation, 'Device recorded, not hand entered');
    });

    test('fails a hand-typed workout when cash is attached', () {
      final result = rule.evaluate(manuallyEnteredRun(), challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'Entered by hand');
    });

    test('flags rather than fails when the challenge permits manual entry', () {
      final lenient = challenge(manualEntryAllowed: true);
      final result = rule.evaluate(manuallyEnteredRun(), lenient);
      expect(result.verdict, Verdict.flag);
      expect(result.explanation, contains('Routed for review'));
    });
  });

  group('RoutePresenceRule — ADR-005 signal 3, treadmill laundering', () {
    const rule = RoutePresenceRule();

    test('passes an outdoor run with a route', () {
      expect(rule.evaluate(cleanRun5k(), challenge()).verdict, Verdict.pass);
    });

    test('passes an indoor run with no route — none is expected', () {
      final result = rule.evaluate(indoorRun(), challenge());
      expect(result.verdict, Verdict.pass);
      expect(result.value, 'Not applicable');
    });

    test('flags an outdoor run with no route', () {
      final result = rule.evaluate(outdoorRunNoRoute(), challenge());
      expect(result.verdict, Verdict.flag);
      expect(result.explanation, contains('Routed for review'));
    });

    test('fails a missing route when the challenge requires one', () {
      final strict = challenge(routeRequired: true);
      final result = rule.evaluate(outdoorRunNoRoute(), strict);
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'No GPS route');
    });

    test(
      'route-required beats "no route expected" — an indoor run cannot '
      'satisfy an outdoor challenge by claiming exemption',
      () {
        final strict = challenge(routeRequired: true);
        expect(rule.evaluate(indoorRun(), strict).verdict, Verdict.fail);
      },
    );
  });

  group('RecordingAppRule', () {
    const rule = RecordingAppRule();

    test('passes a recognised source', () {
      final result = rule.evaluate(cleanRun5k(), challenge());
      expect(result.verdict, Verdict.pass);
      expect(result.value, 'Strava');
    });

    test('flags an unrecognised source rather than failing it', () {
      // Owning the wrong watch is not fraud. It is a human review.
      final result = rule.evaluate(unknownSourceRun(), challenge());
      expect(result.verdict, Verdict.flag);
      expect(result.value, 'RunTracker Pro');
    });

    test('passes everything when the challenge trusts no list', () {
      final open = challenge(trusted: const {});
      expect(rule.evaluate(unknownSourceRun(), open).verdict, Verdict.pass);
    });
  });

  group('RecordingDeviceRule', () {
    const rule = RecordingDeviceRule();

    test('passes when the source reported hardware', () {
      final result = rule.evaluate(cleanRun5k(), challenge());
      expect(result.verdict, Verdict.pass);
      expect(result.value, 'Apple Watch Series 9');
    });

    test('flags when no recording hardware was reported', () {
      final result = rule.evaluate(manuallyEnteredRun(), challenge());
      expect(result.verdict, Verdict.flag);
    });
  });

  group('SampleBoundsRule — ADR-005 signal 6, clock skew', () {
    final rule = SampleBoundsRule(now: now);

    test('passes consistent bounds', () {
      expect(rule.evaluate(cleanRun5k(), challenge()).verdict, Verdict.pass);
    });

    test('fails a future-dated workout', () {
      final result = rule.evaluate(futureDatedRun(), challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.explanation, contains('device clock'));
      expect(result.dimReason, 'Future-dated');
    });

    test('fails when the workout ends before it starts', () {
      final backwards = Workout(
        id: 'w-backwards',
        type: ActivityType.running,
        start: DateTime.utc(2026, 7, 29, 8),
        end: DateTime.utc(2026, 7, 29, 7),
        distance: const Distance.kilometres(5),
        provenance: const Provenance(
          sourceName: 'Strava',
          wasManuallyEntered: false,
          hasRoute: true,
        ),
      );
      expect(rule.evaluate(backwards, challenge()).verdict, Verdict.fail);
    });

    test('flags a workout under a minute long', () {
      final blip = buildWorkout(
        id: 'w-blip',
        start: DateTime.utc(2026, 7, 29, 7),
        duration: const Duration(seconds: 20),
        km: 0.1,
      );
      expect(rule.evaluate(blip, challenge()).verdict, Verdict.flag);
    });
  });

  group('NoDuplicateRule — ADR-005 signal 4, activity replay', () {
    test('passes when nothing overlaps', () {
      final rule = NoDuplicateRule([epicRun42k(), indoorRun()]);
      expect(rule.evaluate(cleanRun5k(), challenge()).verdict, Verdict.pass);
    });

    test('fails when the same source has an overlapping workout', () {
      final rule = NoDuplicateRule([cleanRun5k(), duplicateOf5k()]);
      final result = rule.evaluate(cleanRun5k(), challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'Duplicate');
    });

    test('does not flag a workout against itself', () {
      final rule = NoDuplicateRule([cleanRun5k()]);
      expect(rule.evaluate(cleanRun5k(), challenge()).verdict, Verdict.pass);
    });

    test('overlapping workouts from different sources are not duplicates', () {
      // Two apps recording the same run is a sync artefact the athlete did not
      // cause. Same source overlapping itself is the signal.
      final fromGarmin = buildWorkout(
        id: 'w-5k-garmin',
        start: DateTime.utc(2026, 7, 29, 7, 2),
        duration: const Duration(minutes: 27),
        km: 5,
        sourceName: 'Garmin Connect',
        sourceBundleId: 'com.garmin.connect',
      );
      final rule = NoDuplicateRule([cleanRun5k(), fromGarmin]);
      expect(rule.evaluate(fromGarmin, challenge()).verdict, Verdict.pass);
    });
  });

  group('PlausibleSpeedRule — ADR-005 signal 7, vehicle assist', () {
    const rule = PlausibleSpeedRule();

    test('passes a fast but human marathon', () {
      expect(rule.evaluate(epicRun42k(), challenge()).verdict, Verdict.pass);
    });

    test('fails 60 km in 90 minutes', () {
      final result = rule.evaluate(vehicleAssistedRun(), challenge());
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'Implausible pace');
    });

    test('flags an implausibly slow "run"', () {
      final crawl = buildWorkout(
        id: 'w-crawl',
        start: DateTime.utc(2026, 7, 29, 7),
        duration: const Duration(hours: 3),
        km: 2,
      );
      expect(rule.evaluate(crawl, challenge()).verdict, Verdict.flag);
    });
  });
}
