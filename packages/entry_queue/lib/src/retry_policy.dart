import 'dart:math';

/// Exponential backoff with jitter.
///
/// The jitter is not decoration. Twelve thousand athletes reconnecting after
/// the same event should not synchronise into a thundering herd, and plain
/// exponential backoff guarantees they do exactly that — every client that
/// failed at the same moment retries at the same moment, forever.
final class RetryPolicy {
  const RetryPolicy({
    this.base = const Duration(seconds: 2),
    this.maxDelay = const Duration(minutes: 5),
    this.maxAttempts = 6,
    this.jitterFraction = 0.3,
  })  : assert(jitterFraction >= 0 && jitterFraction < 1, 'jitter must be in [0, 1)'),
        assert(maxAttempts > 0, 'maxAttempts must be positive');

  final Duration base;
  final Duration maxDelay;

  /// After this many failed attempts the record moves to
  /// [OutboxStatus.failed] rather than retrying forever.
  final int maxAttempts;

  /// Delay is multiplied by a factor drawn from
  /// `[1 - jitterFraction, 1 + jitterFraction]`.
  final double jitterFraction;

  /// Delay before attempt number [attempt], 1-based.
  ///
  /// [random] is injectable so the schedule is deterministic under test —
  /// jitter that cannot be pinned down cannot be asserted on.
  Duration delayFor(int attempt, {Random? random}) {
    final capped = attempt.clamp(1, 30);
    final exponential = base * pow(2, capped - 1).toDouble();
    final bounded = exponential > maxDelay ? maxDelay : exponential;

    if (jitterFraction == 0) return bounded;

    final rng = random ?? Random();
    // Uniform in [1 - jitterFraction, 1 + jitterFraction].
    final factor = 1 + (rng.nextDouble() * 2 - 1) * jitterFraction;
    final jittered = bounded * factor;

    return jittered.isNegative ? Duration.zero : jittered;
  }

  bool shouldRetry(int attempts) => attempts < maxAttempts;
}
