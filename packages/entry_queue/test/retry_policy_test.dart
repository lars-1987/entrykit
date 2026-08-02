import 'dart:math';

import 'package:entry_queue/entry_queue.dart';
import 'package:test/test.dart';

void main() {
  group('RetryPolicy without jitter', () {
    const policy = RetryPolicy(
      base: Duration(seconds: 2),
      maxDelay: Duration(minutes: 5),
      jitterFraction: 0,
    );

    test('doubles each attempt', () {
      expect(policy.delayFor(1), const Duration(seconds: 2));
      expect(policy.delayFor(2), const Duration(seconds: 4));
      expect(policy.delayFor(3), const Duration(seconds: 8));
      expect(policy.delayFor(4), const Duration(seconds: 16));
    });

    test('caps at maxDelay', () {
      expect(policy.delayFor(20), const Duration(minutes: 5));
      expect(policy.delayFor(200), const Duration(minutes: 5));
    });

    test('treats attempt 0 as the first attempt', () {
      expect(policy.delayFor(0), const Duration(seconds: 2));
    });
  });

  group('RetryPolicy with jitter', () {
    const policy = RetryPolicy(
      base: Duration(seconds: 10),
      maxDelay: Duration(minutes: 5),
      jitterFraction: 0.3,
    );

    test('stays inside the jitter band', () {
      final random = Random(7);
      for (var attempt = 1; attempt <= 5; attempt++) {
        final undelayed = const RetryPolicy(
          base: Duration(seconds: 10),
          maxDelay: Duration(minutes: 5),
          jitterFraction: 0,
        ).delayFor(attempt);

        for (var i = 0; i < 200; i++) {
          final delay = policy.delayFor(attempt, random: random);
          expect(delay.inMilliseconds, greaterThanOrEqualTo((undelayed.inMilliseconds * 0.7).floor()));
          expect(delay.inMilliseconds, lessThanOrEqualTo((undelayed.inMilliseconds * 1.3).ceil()));
        }
      }
    });

    test('actually spreads clients out — the thundering herd point', () {
      // Twelve thousand athletes reconnecting after the same event must not
      // retry at the same instant. If jitter regressed to a constant, this
      // collapses to one distinct value.
      final random = Random(1);
      final delays = {
        for (var i = 0; i < 500; i++) policy.delayFor(3, random: random).inMilliseconds,
      };

      expect(delays.length, greaterThan(100));
    });

    test('is reproducible for a given seed', () {
      final a = policy.delayFor(3, random: Random(99));
      final b = policy.delayFor(3, random: Random(99));
      expect(a, b);
    });

    test('never returns a negative delay', () {
      final random = Random(3);
      for (var i = 0; i < 500; i++) {
        expect(policy.delayFor(1, random: random).isNegative, isFalse);
      }
    });
  });

  group('shouldRetry', () {
    const policy = RetryPolicy(maxAttempts: 3);

    test('permits retries below the ceiling', () {
      expect(policy.shouldRetry(0), isTrue);
      expect(policy.shouldRetry(2), isTrue);
    });

    test('stops at the ceiling', () {
      expect(policy.shouldRetry(3), isFalse);
      expect(policy.shouldRetry(4), isFalse);
    });
  });
}
