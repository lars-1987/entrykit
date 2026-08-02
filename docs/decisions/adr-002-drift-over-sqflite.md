# ADR-002: drift over sqflite

## Status
Accepted

## Context
Local persistence for the entry outbox and cached leaderboard, offline-first, iOS and Android.

## Decision
drift.

## Reasoning
- Type-safe queries checked at compile time. Hand-written SQL strings in a codebase paying out cash prizes is an avoidable class of bug
- Reactive `Stream` queries feed Riverpod providers directly, so sync status propagates to the UI without manual invalidation
- Real migration tooling with schema versioning and generated test fixtures. The schema will change when sync lands, and the migration path needs to be provable
- Runs on iOS, Android, web and desktop from one codebase

## Consequences
- Build-runner codegen step in the loop
- Larger dependency surface than raw sqflite
- Team members unfamiliar with drift need to learn the DSL

## Alternatives considered

**sqflite.** Thinner and dependency-light, but every one of the four advantages above becomes hand-rolled: no type safety, no reactive queries, manual migration management.

**Isar.** Fast, but v4 development has been effectively stalled and betting a demo of production judgement on a stalling dependency undercuts the point.

**Realm / Atlas Device SDK.** Would have handled sync natively, but MongoDB deprecated Atlas Device Sync. Selecting a deprecated sync product for an offline-first work sample would be an own goal.

**ObjectBox.** Credible. Rejected mainly because drift's SQL foundation keeps the door open to reusing the same schema thinking against Postgres later.
