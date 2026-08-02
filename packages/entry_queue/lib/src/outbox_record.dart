import 'package:entry_core/entry_core.dart';

/// Outbox row lifecycle.
///
/// These four values are the only thing that changes about a row. The payload
/// is immutable after creation, so status transitions are the only writes —
/// which is what makes the retry path safe to reason about.
enum OutboxStatus {
  /// Written locally, waiting for a send attempt.
  pending,

  /// A send is in flight. The dangerous state: the server may already have it.
  inflight,

  /// The server acknowledged it and gave us an authoritative timestamp.
  confirmed,

  /// Retries exhausted. Needs a human or a manual retry.
  failed,
}

/// One queued submission.
///
/// The column set is ADR-004's table, one field per column. Held in memory for
/// this prototype; the shape is chosen so the drift migration is a
/// transcription rather than a redesign.
final class OutboxRecord {
  const OutboxRecord({
    required this.id,
    required this.idempotencyKey,
    required this.payload,
    required this.createdAt,
    this.status = OutboxStatus.pending,
    this.attempts = 0,
    this.nextAttemptAt,
    this.serverReceivedAt,
    this.lastError,
  });

  /// Client-generated UUIDv7. Time-ordered, so the queue is naturally FIFO.
  final String id;

  /// UUIDv4, generated once at entry creation and **never regenerated**.
  ///
  /// This is the whole mechanism. See [Outbox.enqueue].
  final String idempotencyKey;

  /// Immutable after creation.
  final ChallengeEntry payload;

  final OutboxStatus status;

  final int attempts;

  /// When the next send may be attempted. Null when there is nothing pending.
  final DateTime? nextAttemptAt;

  /// Client clock, at creation. Untrusted — never used for ranking.
  final DateTime createdAt;

  /// Authoritative, set from the server's acknowledgement.
  final DateTime? serverReceivedAt;

  final String? lastError;

  bool get isTerminal =>
      status == OutboxStatus.confirmed || status == OutboxStatus.failed;

  /// Whether this row is due for a send attempt at [now].
  bool isDue(DateTime now) {
    if (status != OutboxStatus.pending) return false;
    final next = nextAttemptAt;
    return next == null || !now.isBefore(next);
  }

  OutboxRecord copyWith({
    OutboxStatus? status,
    int? attempts,
    DateTime? nextAttemptAt,
    DateTime? serverReceivedAt,
    String? lastError,
    bool clearNextAttempt = false,
    bool clearError = false,
  }) =>
      OutboxRecord(
        id: id,
        idempotencyKey: idempotencyKey,
        payload: payload,
        createdAt: createdAt,
        status: status ?? this.status,
        attempts: attempts ?? this.attempts,
        nextAttemptAt: clearNextAttempt ? null : (nextAttemptAt ?? this.nextAttemptAt),
        serverReceivedAt: serverReceivedAt ?? this.serverReceivedAt,
        lastError: clearError ? null : (lastError ?? this.lastError),
      );
}

/// What the Leaderboard screen's badge shows.
enum SyncStatus {
  /// Nothing outstanding.
  synced('Synced'),

  /// A send is in flight right now.
  syncing('Syncing'),

  /// Written locally, not yet sent.
  queued('Queued'),

  /// Sent at least once, waiting on backoff before trying again.
  retrying('Retrying'),

  /// Retries exhausted.
  failed('Failed');

  const SyncStatus(this.label);

  final String label;
}

/// Reduces the queue to the single badge the spec asks for.
///
/// Worst-first: a failure matters more than an in-flight send, which matters
/// more than a quiet queue.
SyncStatus syncStatusOf(Iterable<OutboxRecord> records) {
  var sawInflight = false;
  var sawRetrying = false;
  var sawQueued = false;

  for (final r in records) {
    switch (r.status) {
      case OutboxStatus.failed:
        return SyncStatus.failed;
      case OutboxStatus.inflight:
        sawInflight = true;
      case OutboxStatus.pending:
        if (r.attempts > 0) {
          sawRetrying = true;
        } else {
          sawQueued = true;
        }
      case OutboxStatus.confirmed:
        break;
    }
  }

  if (sawInflight) return SyncStatus.syncing;
  if (sawRetrying) return SyncStatus.retrying;
  if (sawQueued) return SyncStatus.queued;
  return SyncStatus.synced;
}
