# ADR-004: Offline queue and idempotency

## Status
Accepted (design). Implementation deferred past weekend one.

## Context
An athlete finishes a trail run in a dead spot and submits an entry to a leaderboard with cash on the line. The submission must survive no connectivity, flaky connectivity, and app termination. Duplicate submissions must be impossible, because a duplicate on a prize leaderboard is a payout dispute.

This is why offline-first is a requirement here rather than a nice-to-have, and it is worth stating plainly: most offline-first justifications are decorative. This one is not.

## Decision
Outbox pattern. Client-generated idempotency key per entry. Server deduplicates on that key.

## Design

Entry is written to a local `outbox` table before any network call:

| Column | Purpose |
|---|---|
| `id` (UUIDv7) | client-generated, time-ordered |
| `idempotency_key` | UUIDv4, generated once at creation, never regenerated on retry |
| `payload` | serialised entry |
| `status` | pending / inflight / confirmed / failed |
| `attempts` | retry count |
| `next_attempt_at` | exponential backoff with jitter |
| `created_at` | client clock |
| `server_received_at` | authoritative, set on confirm |

Rules:
- The key is generated **once, at entry creation**, and persists across retries and app restarts. Regenerating on retry defeats the entire mechanism, which is the most common way this pattern is implemented wrong.
- Retry with exponential backoff plus jitter. Twelve thousand athletes reconnecting after the same event should not synchronise into a thundering herd.
- `created_at` from the client clock is treated as **untrusted**. Ranking uses `server_received_at`. Client clock skew is a cheat vector, not a bug.
- Status transitions are the only writes to the row, so the payload is immutable after creation.

## The case that actually matters

Network dies after the server received the request but before the client got the response. The client cannot distinguish this from a failure, so it must retry, and the server must absorb the retry silently. Without an idempotency key this posts twice. With one it is a no-op returning the original result.

## Consequences
- Server must persist keys long enough to cover the retry window
- Local DB grows until confirmed rows are pruned
- Adds a round trip's worth of state machine to something that looks trivial

## Alternatives considered

**Fire and forget with a retry timer in memory.** Loses everything on app kill. Unacceptable when money is attached.

**Server-side dedup on content hash.** Two genuinely identical workouts submitted deliberately become indistinguishable from a retry. Explicit keys are unambiguous.

**Sync engine (PowerSync, ElectricSQL).** Genuinely good, and worth revisiting for a full bidirectional sync. Rejected here because a single-direction outbox is the whole requirement, and adopting a sync engine to solve it would be reaching for a large dependency to avoid writing about 200 lines.
