import 'dart:math';

import 'package:entry_core/entry_core.dart';
import 'package:entry_queue/entry_queue.dart';
import 'package:test/test.dart';

void main() {
  final now = DateTime.utc(2026, 8, 3, 6);

  ChallengeEntry entry({String id = 'e1'}) {
    final workout = Workout(
      id: 'w-$id',
      type: ActivityType.running,
      start: DateTime.utc(2026, 8, 1, 7),
      end: DateTime.utc(2026, 8, 1, 7, 28),
      distance: const Distance.kilometres(5),
      provenance: const Provenance(
        sourceName: 'Strava',
        sourceBundleId: 'com.strava.stravaride',
        deviceName: 'Apple Watch Series 9',
        wasManuallyEntered: false,
        hasRoute: true,
      ),
    );
    return ChallengeEntry(
      challengeId: 'longest-run',
      athleteId: 'athlete-1',
      workout: workout,
      verdict: Verdict.pass,
      checkSummary: const {'manual_entry': Verdict.pass},
      createdAt: now,
    );
  }

  Outbox build(FakeEntryTransport transport, {RetryPolicy? policy}) => Outbox(
        transport: transport,
        policy: policy ?? const RetryPolicy(base: Duration(seconds: 2)),
        random: Random(42),
        clock: () => now,
      );

  FakeEntryTransport transportWith(NetworkCondition condition) =>
      FakeEntryTransport(condition: condition, latency: Duration.zero);

  group('enqueue', () {
    test('writes to the queue before any network call', () {
      final transport = transportWith(NetworkCondition.offline);
      final outbox = build(transport);

      final record = outbox.enqueue(entry());

      expect(record.status, OutboxStatus.pending);
      expect(record.attempts, 0);
      expect(outbox.records, hasLength(1));
      expect(transport.attemptsByKey, isEmpty, reason: 'nothing sent yet');
    });

    test('takes the idempotency key from the entry rather than minting one', () {
      final e = entry();
      final outbox = build(transportWith(NetworkCondition.online));

      expect(outbox.enqueue(e).idempotencyKey, e.idempotencyKey);
    });

    test('emits on the change stream', () async {
      final outbox = build(transportWith(NetworkCondition.online));
      final emissions = <List<OutboxRecord>>[];
      final sub = outbox.changes.listen(emissions.add);

      outbox.enqueue(entry());
      await Future<void>.delayed(Duration.zero);

      expect(emissions, hasLength(1));
      expect(emissions.single, hasLength(1));
      await sub.cancel();
      outbox.dispose();
    });
  });

  group('happy path', () {
    test('confirms and records the authoritative server timestamp', () async {
      final transport = transportWith(NetworkCondition.online);
      final outbox = build(transport);
      outbox.enqueue(entry());

      final confirmed = await outbox.flush();

      expect(confirmed, 1);
      final record = outbox.records.single;
      expect(record.status, OutboxStatus.confirmed);
      expect(record.serverReceivedAt, isNotNull);
      expect(record.attempts, 1);
      expect(outbox.status, SyncStatus.synced);
      expect(transport.server.entryCount, 1);
    });

    test('a confirmed record is not re-sent by a later flush', () async {
      final transport = transportWith(NetworkCondition.online);
      final outbox = build(transport);
      outbox.enqueue(entry());

      await outbox.flush();
      await outbox.flush();

      expect(transport.attemptsByKey.values.single, 1);
      expect(transport.server.entryCount, 1);
    });
  });

  group('offline', () {
    test('keeps the record pending and schedules a retry', () async {
      final outbox = build(transportWith(NetworkCondition.offline));
      outbox.enqueue(entry());

      await outbox.flush();

      final record = outbox.records.single;
      expect(record.status, OutboxStatus.pending);
      expect(record.attempts, 1);
      expect(record.nextAttemptAt, isNotNull);
      expect(record.nextAttemptAt!.isAfter(now), isTrue);
      expect(record.lastError, 'No connection.');
      expect(outbox.status, SyncStatus.retrying);
    });

    test('backoff suppresses the next flush until the delay elapses', () async {
      final transport = transportWith(NetworkCondition.offline);
      final outbox = build(transport);
      outbox.enqueue(entry());

      await outbox.flush();
      await outbox.flush(); // still inside the backoff window

      expect(transport.attemptsByKey.values.single, 1);
    });

    test('gives up after maxAttempts and marks the record failed', () async {
      final transport = transportWith(NetworkCondition.offline);
      final outbox = build(
        transport,
        policy: const RetryPolicy(maxAttempts: 3, jitterFraction: 0),
      );
      outbox.enqueue(entry());

      for (var i = 0; i < 3; i++) {
        outbox.retryNow();
        await outbox.flush();
      }

      expect(outbox.records.single.status, OutboxStatus.failed);
      expect(outbox.records.single.attempts, 3);
      expect(outbox.status, SyncStatus.failed);
    });
  });

  group('flaky', () {
    test('recovers on the second attempt without creating a second entry', () async {
      final transport = transportWith(NetworkCondition.flaky);
      final outbox = build(transport);
      outbox.enqueue(entry());

      await outbox.flush();
      expect(outbox.records.single.status, OutboxStatus.pending);

      outbox.retryNow();
      await outbox.flush();

      expect(outbox.records.single.status, OutboxStatus.confirmed);
      expect(transport.server.entryCount, 1);
    });
  });

  group('the case that actually matters — ADR-004', () {
    test(
      'server receives it, response is lost, client retries, and the '
      'leaderboard still has exactly one entry',
      () async {
        final transport = transportWith(NetworkCondition.droppedResponse);
        final outbox = build(transport);
        final queued = outbox.enqueue(entry());

        // Attempt one: the server commits, the reply never arrives. From the
        // client's side this is indistinguishable from total failure.
        await outbox.flush();

        expect(outbox.records.single.status, OutboxStatus.pending);
        expect(
          transport.server.entryCount,
          1,
          reason: 'the server did receive it',
        );
        expect(transport.server.hasSeen(queued.idempotencyKey), isTrue);

        // The network comes back. The client must retry, because it cannot
        // know. Without an idempotency key this is the double payout.
        transport.condition = NetworkCondition.online;
        outbox.retryNow();
        await outbox.flush();

        expect(outbox.records.single.status, OutboxStatus.confirmed);
        expect(
          transport.server.entryCount,
          1,
          reason: 'the retry must be absorbed, not counted',
        );
        expect(transport.attemptsByKey[queued.idempotencyKey], 2);
      },
    );

    test('the retry carries the original key, not a fresh one', () async {
      final transport = transportWith(NetworkCondition.droppedResponse);
      final outbox = build(transport);
      final original = outbox.enqueue(entry()).idempotencyKey;

      await outbox.flush();
      outbox.retryNow();
      transport.condition = NetworkCondition.online;
      await outbox.flush();

      expect(outbox.records.single.idempotencyKey, original);
      expect(
        transport.attemptsByKey.keys,
        [original],
        reason: 'a regenerated key would show up here as a second entry',
      );
    });

    test('the confirmed timestamp is the one from the first receipt', () async {
      var tick = now;
      final server = FakeEntryServer(clock: () => tick);
      final transport = FakeEntryTransport(
        server: server,
        condition: NetworkCondition.droppedResponse,
        latency: Duration.zero,
      );
      final outbox = build(transport);
      outbox.enqueue(entry());

      await outbox.flush();
      final firstReceipt = tick;

      // Time moves on before the retry lands.
      tick = now.add(const Duration(minutes: 7));
      transport.condition = NetworkCondition.online;
      outbox.retryNow();
      await outbox.flush();

      expect(
        outbox.records.single.serverReceivedAt,
        firstReceipt.toUtc(),
        reason: 'ranking must not shift because a response was slow',
      );
    });
  });

  group('surviving a relaunch', () {
    test('a queued entry restored from a snapshot keeps its key and sends once',
        () async {
      final server = FakeEntryServer(clock: () => now);
      final first = FakeEntryTransport(
        server: server,
        condition: NetworkCondition.offline,
        latency: Duration.zero,
      );
      final outbox = build(first);
      final original = outbox.enqueue(entry()).idempotencyKey;
      await outbox.flush();

      // App is killed. Everything not in the snapshot is gone.
      final snapshot = outbox.snapshot();
      outbox.dispose();

      // Relaunch against the same server, back online.
      final second = FakeEntryTransport(
        server: server,
        latency: Duration.zero,
      );
      final restored = Outbox(
        transport: second,
        random: Random(42),
        clock: () => now,
        restore: snapshot,
      );

      expect(restored.records, hasLength(1));
      expect(restored.records.single.idempotencyKey, original);
      expect(restored.records.single.attempts, 1, reason: 'attempt history survives');

      restored.retryNow();
      await restored.flush();

      expect(restored.records.single.status, OutboxStatus.confirmed);
      expect(server.entryCount, 1);
      restored.dispose();
    });
  });

  group('housekeeping', () {
    test('pruneConfirmed drops confirmed rows and leaves the rest', () async {
      final outbox = build(transportWith(NetworkCondition.online));
      outbox.enqueue(entry(id: 'a'));
      await outbox.flush();
      outbox.enqueue(entry(id: 'b'));

      expect(outbox.pruneConfirmed(), 1);
      expect(outbox.records, hasLength(1));
      expect(outbox.records.single.status, OutboxStatus.pending);
    });

    test('outstanding excludes terminal rows', () async {
      final outbox = build(transportWith(NetworkCondition.online));
      outbox.enqueue(entry(id: 'a'));
      await outbox.flush();
      outbox.enqueue(entry(id: 'b'));

      expect(outbox.outstanding, hasLength(1));
    });
  });

  group('syncStatusOf', () {
    OutboxRecord record(OutboxStatus status, {int attempts = 0}) => OutboxRecord(
          id: 'r',
          idempotencyKey: 'k',
          payload: entry(),
          createdAt: now,
          status: status,
          attempts: attempts,
        );

    test('an empty queue is synced', () {
      expect(syncStatusOf(const []), SyncStatus.synced);
    });

    test('all confirmed is synced', () {
      expect(syncStatusOf([record(OutboxStatus.confirmed)]), SyncStatus.synced);
    });

    test('a never-attempted pending row is queued', () {
      expect(syncStatusOf([record(OutboxStatus.pending)]), SyncStatus.queued);
    });

    test('a pending row with attempts is retrying', () {
      expect(
        syncStatusOf([record(OutboxStatus.pending, attempts: 2)]),
        SyncStatus.retrying,
      );
    });

    test('inflight outranks queued', () {
      expect(
        syncStatusOf([record(OutboxStatus.pending), record(OutboxStatus.inflight)]),
        SyncStatus.syncing,
      );
    });

    test('failed outranks everything', () {
      expect(
        syncStatusOf([record(OutboxStatus.inflight), record(OutboxStatus.failed)]),
        SyncStatus.failed,
      );
    });
  });
}
