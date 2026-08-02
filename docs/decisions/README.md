# Decision records

Five decisions, written at the time rather than reconstructed afterwards. Each
records what was chosen, why, what it costs, and what was rejected.

| | Decision | The interesting part |
|---|---|---|
| [ADR-001](adr-001-riverpod-over-bloc.md) | Riverpod over Bloc | Why the choice is confined to `app/`, and why it is reversible |
| [ADR-002](adr-002-drift-over-sqflite.md) | drift over sqflite | Isar and Atlas Device Sync were both rejected for dependency health |
| [ADR-003](adr-003-package-boundaries-for-portability.md) | Package boundaries | Includes the honest caveat about what a four-package prototype is actually evidence of |
| [ADR-004](adr-004-offline-queue-and-idempotency.md) | Offline queue and idempotency | The case that matters: the server received it and the response was lost |
| [ADR-005](adr-005-provenance-as-the-verification-primitive.md) | Provenance as the verification primitive | Includes a seven-signal fraud appendix |

The alternatives sections are the point. A decision recorded without its
rejected options is an assertion, not a decision.
