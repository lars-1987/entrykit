import 'package:entry_core/entry_core.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  EntryEvaluation evaluate(Workout w, {List<Workout> corpus = const [], Challenge? c}) =>
      EntryEvaluator.standard(now: now, corpus: corpus).evaluate(w, c ?? challenge());

  group('verdict aggregation', () {
    test('a clean run passes every rule and needs no human', () {
      final result = evaluate(cleanRun5k());

      expect(
        result.checks.where((c) => c.verdict != Verdict.pass),
        isEmpty,
        reason: 'clean run tripped: '
            '${result.checks.where((c) => c.verdict != Verdict.pass).map((c) => c.id)}',
      );
      expect(result.verdict, Verdict.pass);
      expect(result.canSubmit, isTrue);
      expect(result.requiresReview, isFalse);
      expect(result.dimReason, isNull);
    });

    test('the worst verdict wins', () {
      // Unknown source flags; hand entry fails. Overall must be fail.
      final both = buildWorkout(
        id: 'w-both',
        start: DateTime.utc(2026, 7, 30, 9),
        duration: const Duration(hours: 1),
        km: 10,
        sourceName: 'RunTracker Pro',
        sourceBundleId: 'com.example.runtracker',
        manual: true,
        hasRoute: false,
        deviceName: null,
      );
      final result = evaluate(both);

      expect(result.verdict, Verdict.fail);
      expect(result.canSubmit, isFalse);
      expect(result.flags, isNotEmpty);
      expect(result.failures, isNotEmpty);
    });
  });

  group('flag versus fail — the product argument', () {
    test('a flagged entry is still submittable, it just routes to a human', () {
      final result = evaluate(unknownSourceRun());

      expect(result.verdict, Verdict.flag);
      expect(result.canSubmit, isTrue, reason: 'a flag must not block submission');
      expect(result.requiresReview, isTrue);
    });

    test('a failed entry cannot be submitted', () {
      final result = evaluate(manuallyEnteredRun());

      expect(result.verdict, Verdict.fail);
      expect(result.canSubmit, isFalse);
      expect(result.requiresReview, isFalse);
    });
  });

  group('dimReason for the run list', () {
    test('reports the failing reason', () {
      expect(evaluate(outsideWindowRun()).dimReason, 'Outside window');
      expect(evaluate(manuallyEnteredRun()).dimReason, 'Entered by hand');
    });

    test('a failure outranks a flag', () {
      final result = evaluate(
        buildWorkout(
          id: 'w-mixed',
          start: DateTime.utc(2026, 7, 20, 7), // outside window -> fail
          duration: const Duration(minutes: 40),
          km: 6,
          hasRoute: false, // outdoor, no route -> flag
        ),
      );
      expect(result.dimReason, 'Outside window');
    });
  });

  group('rule grouping for the Verify screen', () {
    test('splits eligibility from provenance and loses nothing', () {
      final result = evaluate(cleanRun5k());

      expect(result.eligibilityChecks, isNotEmpty);
      expect(result.provenanceChecks, isNotEmpty);
      expect(
        result.eligibilityChecks.length + result.provenanceChecks.length,
        result.checks.length,
      );
    });

    test('covers every row the Product Spec puts on the Verify table', () {
      final ids = evaluate(cleanRun5k()).checks.map((c) => c.id).toSet();

      expect(
        ids,
        containsAll(<String>[
          'recording_app',
          'recording_device',
          'manual_entry',
          'route_presence',
          'sample_bounds',
          'no_duplicate',
        ]),
      );
    });
  });

  group('the rule list is a list, not an if-chain', () {
    test('a challenge can compose its own rules', () {
      // Adding a rule is adding a class to a list. That is the whole claim in
      // ADR-003, so it gets a test.
      const evaluator = EntryEvaluator([WithinWindowRule()]);
      final result = evaluator.evaluate(manuallyEnteredRun(), challenge());

      expect(result.checks, hasLength(1));
      expect(result.verdict, Verdict.pass, reason: 'manual entry is not checked here');
    });
  });

  group('duplicate detection through the evaluator', () {
    test('passes when the corpus holds no overlap', () {
      expect(evaluate(cleanRun5k(), corpus: [epicRun42k()]).verdict, Verdict.pass);
    });

    test('fails when the corpus holds an overlapping run from the same source', () {
      final result = evaluate(cleanRun5k(), corpus: [cleanRun5k(), duplicateOf5k()]);
      expect(result.verdict, Verdict.fail);
      expect(result.dimReason, 'Duplicate');
    });
  });

  group('ChallengeEntry', () {
    ChallengeEntry entryFor(EntryEvaluation e) => ChallengeEntry(
          challengeId: e.challenge.id,
          athleteId: 'athlete-1',
          workout: e.workout,
          verdict: e.verdict,
          checkSummary: {for (final c in e.checks) c.id: c.verdict},
          createdAt: now,
        );

    test('generates a v7 id and a v4 idempotency key', () {
      final entry = entryFor(evaluate(cleanRun5k()));

      expect(entry.id[14], '7', reason: 'UUID version nibble');
      expect(entry.idempotencyKey[14], '4');
      expect(entry.id, isNot(entry.idempotencyKey));
    });

    test('the idempotency key survives copyWith — never regenerated', () {
      // ADR-004: regenerating on retry defeats the entire mechanism.
      final entry = entryFor(evaluate(cleanRun5k()));
      final confirmed = entry.copyWith(serverReceivedAt: now);

      expect(confirmed.idempotencyKey, entry.idempotencyKey);
      expect(confirmed.id, entry.id);
      expect(confirmed.serverReceivedAt, isNotNull);
    });

    test('carries the check summary so an official sees what the client saw', () {
      final entry = entryFor(evaluate(unknownSourceRun()));

      expect(entry.requiresReview, isTrue);
      expect(entry.checkSummary['recording_app'], Verdict.flag);
      expect(entry.checkSummary['manual_entry'], Verdict.pass);
    });

    test('client createdAt is recorded but is not the ranking clock', () {
      final entry = entryFor(evaluate(cleanRun5k()));

      expect(entry.createdAt.isUtc, isTrue);
      expect(entry.serverReceivedAt, isNull, reason: 'only the server sets this');
    });
  });
}
