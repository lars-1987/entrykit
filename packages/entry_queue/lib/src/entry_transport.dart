import 'outbox_record.dart';

/// A successful acknowledgement from the server.
final class TransportAck {
  const TransportAck({required this.serverReceivedAt, required this.wasDuplicate});

  /// Authoritative timestamp. This, not the client clock, is what ranking uses.
  final DateTime serverReceivedAt;

  /// True when the server had already seen this idempotency key and returned
  /// the original result instead of creating a second entry.
  final bool wasDuplicate;
}

/// Raised when a send does not complete. Says nothing about whether the server
/// received the request — the client genuinely cannot tell, which is the whole
/// problem.
class TransportException implements Exception {
  const TransportException(this.message, {this.retryable = true});

  final String message;
  final bool retryable;

  @override
  String toString() => 'TransportException: $message';
}

/// How a queued entry reaches the server.
abstract class EntryTransport {
  /// Send [record], keyed on [OutboxRecord.idempotencyKey].
  ///
  /// The server must treat a repeated key as a no-op that returns the original
  /// result. Throws [TransportException] when the send does not complete.
  Future<TransportAck> send(OutboxRecord record);
}

/// Network conditions the demo can be driven through.
///
/// Airplane mode proves almost nothing. The bugs live in flaky, and
/// specifically in [droppedResponse].
enum NetworkCondition {
  online('Online', 'Sends succeed'),

  offline('Offline', 'Sends fail before leaving the device'),

  /// The case that actually matters, per ADR-004: the server receives the
  /// request and the response never arrives. The client cannot distinguish
  /// this from a failure, so it retries — and the idempotency key is the only
  /// thing standing between that retry and a double payout.
  droppedResponse('Response dropped', 'Server receives it, reply is lost'),

  /// Fails once, then succeeds. The ordinary flaky case.
  flaky('Flaky', 'First attempt fails, later ones succeed');

  const NetworkCondition(this.label, this.description);

  final String label;
  final String description;
}

/// Stands in for the server. Deduplicates on idempotency key, which is the
/// half of the contract that lives on the other side of the wire.
final class FakeEntryServer {
  FakeEntryServer({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// Idempotency key to the timestamp the server first received it.
  final Map<String, DateTime> _receivedByKey = {};

  /// Entries the server considers real. One per key, no matter how many times
  /// the client retries.
  int get entryCount => _receivedByKey.length;

  bool hasSeen(String idempotencyKey) => _receivedByKey.containsKey(idempotencyKey);

  /// Record a submission. Repeats are a no-op returning the original time.
  TransportAck receive(String idempotencyKey) {
    final existing = _receivedByKey[idempotencyKey];
    if (existing != null) {
      return TransportAck(serverReceivedAt: existing, wasDuplicate: true);
    }
    final at = _clock().toUtc();
    _receivedByKey[idempotencyKey] = at;
    return TransportAck(serverReceivedAt: at, wasDuplicate: false);
  }

  void reset() => _receivedByKey.clear();
}

/// A transport that can be driven into each failure mode on demand.
final class FakeEntryTransport implements EntryTransport {
  FakeEntryTransport({
    FakeEntryServer? server,
    this.condition = NetworkCondition.online,
    this.latency = const Duration(milliseconds: 400),
  }) : server = server ?? FakeEntryServer();

  final FakeEntryServer server;

  /// Mutable so the demo can change conditions between attempts.
  NetworkCondition condition;

  final Duration latency;

  /// Attempts seen per idempotency key, including the ones that "failed".
  final Map<String, int> attemptsByKey = {};

  @override
  Future<TransportAck> send(OutboxRecord record) async {
    final key = record.idempotencyKey;
    final attempt = (attemptsByKey[key] ?? 0) + 1;
    attemptsByKey[key] = attempt;

    if (latency != Duration.zero) await Future<void>.delayed(latency);

    switch (condition) {
      case NetworkCondition.offline:
        throw const TransportException('No connection.');

      case NetworkCondition.flaky:
        if (attempt == 1) {
          throw const TransportException('Connection reset.');
        }
        return server.receive(key);

      case NetworkCondition.droppedResponse:
        // Order matters, and it is the entire point. The server commits
        // first, then the response is lost. Reversing these two lines would
        // make the test pass for the wrong reason.
        server.receive(key);
        throw const TransportException('Connection lost after send.');

      case NetworkCondition.online:
        return server.receive(key);
    }
  }
}
