import 'dart:async';
import 'dart:math';

import 'package:entry_core/entry_core.dart';

import 'entry_transport.dart';
import 'outbox_record.dart';
import 'retry_policy.dart';

/// The outbox.
///
/// An entry is written here **before** any network call, so a submission
/// survives no connectivity, flaky connectivity and app termination. Most
/// offline-first justifications are decorative; this one is a leaderboard with
/// cash on it, where a duplicate is a payout dispute. See ADR-004.
///
/// In-memory for this prototype. The record shape, the state machine and the
/// retry schedule are the drift design — swapping the storage is replacing
/// [snapshot] and [restore] with queries, not a redesign.
final class Outbox {
  Outbox({
    required this.transport,
    this.policy = const RetryPolicy(),
    Random? random,
    DateTime Function()? clock,
    List<OutboxRecord> restore = const [],
  })  : _random = random ?? Random(),
        _clock = clock ?? DateTime.now,
        _records = [...restore];

  final EntryTransport transport;
  final RetryPolicy policy;

  final Random _random;
  final DateTime Function() _clock;

  final List<OutboxRecord> _records;
  final StreamController<List<OutboxRecord>> _changes =
      StreamController<List<OutboxRecord>>.broadcast();

  /// Reactive view of the queue.
  ///
  /// drift would give this as a query stream; the shape is the same so the
  /// providers watching it do not change when persistence lands.
  Stream<List<OutboxRecord>> get changes => _changes.stream;

  List<OutboxRecord> get records => List.unmodifiable(_records);

  SyncStatus get status => syncStatusOf(_records);

  /// Rows still owed to the server.
  List<OutboxRecord> get outstanding =>
      _records.where((r) => !r.isTerminal).toList();

  /// Write an entry to the queue.
  ///
  /// The idempotency key comes from the [ChallengeEntry], which generated it
  /// once at creation. It is deliberately not minted here: minting per-send is
  /// the most common way this pattern is implemented wrong, and it silently
  /// removes every guarantee the queue is supposed to provide.
  OutboxRecord enqueue(ChallengeEntry entry) {
    final now = _clock().toUtc();
    final record = OutboxRecord(
      id: entry.id,
      idempotencyKey: entry.idempotencyKey,
      payload: entry,
      createdAt: now,
    );
    _records.add(record);
    _emit();
    return record;
  }

  /// Attempt every record that is due.
  ///
  /// Returns the number of records confirmed by this pass.
  Future<int> flush() async {
    var confirmed = 0;
    final now = _clock().toUtc();

    for (final record in _records.where((r) => r.isDue(now)).toList()) {
      final result = await _attempt(record);
      if (result) confirmed++;
    }
    return confirmed;
  }

  Future<bool> _attempt(OutboxRecord record) async {
    _replace(record.copyWith(status: OutboxStatus.inflight, clearError: true));
    _emit();

    try {
      final ack = await transport.send(_byId(record.id));
      _replace(
        _byId(record.id).copyWith(
          status: OutboxStatus.confirmed,
          attempts: record.attempts + 1,
          serverReceivedAt: ack.serverReceivedAt,
          clearNextAttempt: true,
          clearError: true,
        ),
      );
      _emit();
      return true;
    } on TransportException catch (e) {
      final attempts = record.attempts + 1;
      final giveUp = !e.retryable || !policy.shouldRetry(attempts);

      _replace(
        _byId(record.id).copyWith(
          status: giveUp ? OutboxStatus.failed : OutboxStatus.pending,
          attempts: attempts,
          nextAttemptAt: giveUp
              ? null
              : _clock().toUtc().add(policy.delayFor(attempts, random: _random)),
          clearNextAttempt: giveUp,
          lastError: e.message,
        ),
      );
      _emit();
      return false;
    }
  }

  /// Clear the backoff on every pending record so the next [flush] tries
  /// immediately. What "pull to refresh" does.
  void retryNow() {
    for (final record in _records.toList()) {
      if (record.status == OutboxStatus.pending || record.status == OutboxStatus.failed) {
        _replace(
          record.copyWith(status: OutboxStatus.pending, clearNextAttempt: true),
        );
      }
    }
    _emit();
  }

  /// Drop confirmed rows. The local queue grows until this is called.
  int pruneConfirmed() {
    final before = _records.length;
    _records.removeWhere((r) => r.status == OutboxStatus.confirmed);
    _emit();
    return before - _records.length;
  }

  /// Everything that would survive a restart.
  ///
  /// The seam for persistence: today this hands back a list, tomorrow it is a
  /// table. Used by the demo's simulated relaunch.
  List<OutboxRecord> snapshot() => List.unmodifiable(_records);

  void _replace(OutboxRecord updated) {
    final index = _records.indexWhere((r) => r.id == updated.id);
    if (index >= 0) _records[index] = updated;
  }

  OutboxRecord _byId(String id) => _records.firstWhere((r) => r.id == id);

  void _emit() {
    if (!_changes.isClosed) _changes.add(List.unmodifiable(_records));
  }

  void dispose() => _changes.close();
}
