# ADR-003: Package boundaries for portability

## Status
Accepted

## Context
This is a prototype of a feature that belongs in an existing production app. A monolithic demo cannot be evaluated for whether the author can work inside someone else's codebase.

## Decision
Four packages. `entry_core` (pure Dart domain), `workout_source` (interface plus platform implementations), `entry_queue` (persistence and retry), `app` (Flutter shell).

Dependency direction is strictly inward. `entry_core` depends on nothing.

## Reasoning
- A pure-Dart domain package with no Flutter dependency can be tested in two seconds and reused from a CLI, a server, or a different UI framework
- Putting `workout_source` behind an interface makes Strava, Garmin and COROS additive rather than invasive, matching the published roadmap
- Confining Riverpod to `app/` makes the state management decision reversible, which is the honest position for an outside contributor with no knowledge of the house style

## Consequences
- More initial setup than a single-package project, roughly 30 minutes
- Melos or manual path dependencies for local package wiring
- Overkill for a prototype considered purely as a prototype

## The honest caveat, recorded deliberately

Nobody merges an outside candidate's packages into production, and this document does not pretend otherwise. The structure is not a delivery mechanism. It is evidence of how the author thinks about module boundaries, and specifically that a state management library should not metastasise through a domain layer. That is the actual question behind a founding engineer hire, and clean seams answer it better than any feature would.
