import '../ids.dart';
import '../rules/rule.dart';
import 'workout.dart';

/// An athlete's submission to a challenge.
///
/// entry_core emits a plain [ChallengeEntry] and makes no assumption about
/// anyone's schema. Persistence is the caller's problem (ADR-003).
final class ChallengeEntry {
  ChallengeEntry({
    required this.challengeId,
    required this.athleteId,
    required this.workout,
    required this.verdict,
    required this.checkSummary,
    required DateTime createdAt,
    String? id,
    String? idempotencyKey,
    this.serverReceivedAt,
  })  : id = id ?? uuidV7(at: createdAt),
        // Generated once, here, at creation. Never regenerated on retry —
        // regenerating is the most common way this pattern is implemented
        // wrong, and it defeats the entire mechanism. See ADR-004.
        idempotencyKey = idempotencyKey ?? uuidV4(),
        createdAt = createdAt.toUtc();

  /// Client-generated UUIDv7. Time-ordered, so the outbox is naturally FIFO.
  final String id;

  /// UUIDv4, stable across every retry and app restart.
  final String idempotencyKey;

  final String challengeId;
  final String athleteId;
  final Workout workout;

  /// The worst verdict at submission time. A `flag` entry is accepted and
  /// routed to a human; a `fail` entry never reaches here.
  final Verdict verdict;

  /// Rule id to verdict, carried with the entry so the official reviewing a
  /// flagged submission sees what the client saw.
  final Map<String, Verdict> checkSummary;

  /// Client clock. Treated as **untrusted** — it is a cheat vector, not a
  /// timestamp. Ranking never uses this.
  final DateTime createdAt;

  /// Authoritative, set on confirm. Ranking ties break on this.
  final DateTime? serverReceivedAt;

  bool get requiresReview => verdict == Verdict.flag;

  ChallengeEntry copyWith({DateTime? serverReceivedAt}) => ChallengeEntry(
        id: id,
        idempotencyKey: idempotencyKey,
        challengeId: challengeId,
        athleteId: athleteId,
        workout: workout,
        verdict: verdict,
        checkSummary: checkSummary,
        createdAt: createdAt,
        serverReceivedAt: serverReceivedAt ?? this.serverReceivedAt,
      );
}
