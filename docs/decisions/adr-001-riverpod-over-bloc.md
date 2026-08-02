# ADR-001: Riverpod over Bloc

## Status
Accepted

## Context
Flutter state management for a 48-hour solo build with a domain layer intended to survive being lifted into another codebase.

## Decision
Riverpod in `app/`. No state management library anywhere else.

## Reasoning
- Compile-time safe dependency injection, so wiring errors surface at build rather than runtime
- Provider overrides make widget tests trivial without a mocking framework
- Substantially less ceremony per unit of behaviour than event/state class pairs, which matters against a two-day clock
- `AsyncValue` models loading / data / error natively, which is exactly the shape of both Health reads and queue sync

## Consequences
- Anyone reading the code who is fluent in Bloc has a small ramp
- Provider graph can sprawl without discipline. Mitigated by keeping it confined to `app/`

## Alternatives considered

**Bloc.** The stronger choice for a larger team: enforced convention, explicit event traceability, and an easier time onboarding engineers who have never seen the codebase. For a distributed team debugging production state transitions, the event log is worth the boilerplate.

**Position for the interview:** this is a solo 48-hour build, so I optimised for iteration speed and confined the choice to the shell layer specifically so it is reversible. If the house style is Bloc, I would adopt Bloc without argument, and the domain packages here would wire to it without a line of logic changing. The architecture is the opinion. The state library is not.

**setState.** Insufficient once the outbox needs to notify multiple screens of sync status changes.
