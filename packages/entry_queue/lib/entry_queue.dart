/// Outbox and retry policy for challenge entries.
///
/// In-memory for this prototype. The record shape, state machine and retry
/// schedule are the drift-backed design from ADR-004 — persistence is a
/// substitution, not a redesign.
library;

export 'src/entry_transport.dart';
export 'src/outbox.dart';
export 'src/outbox_record.dart';
export 'src/retry_policy.dart';
