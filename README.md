# EntryKit

A Flutter prototype of direct fitness-tracker integration for challenge entry
submission.

Athletes currently prove a challenge entry with a screenshot from Strava, Apple
Health, Garmin or COROS, and an official reviews every submission by hand.
EntryKit reads the workout directly from the platform Health store instead.

**The claim is not that this is faster. It is that it is auditable.**

A screenshot proves nothing about provenance. It cannot distinguish a recorded
workout from a hand-typed one, an edited image from an original, or one
athlete's activity from another's. HealthKit and Health Connect expose the
source app, the recording device, a manual-entry flag and whether a GPS route
exists. That metadata kills whole classes of fraud with no human involved, and
turns officials from reviewers into exception handlers.

---

## Running it

```bash
flutter pub get
```

```bash
cd app && flutter run
```

There is a **demo panel** behind the slider icon in the top right. It switches
between the states that normally require a rebuild to reach — no workouts,
permission denied, partial grant, Health Connect missing — and the network
conditions, including the one that matters (server receives the request, reply
is lost). It also holds a live view of the outbox and a **Simulate relaunch**
button.

```bash
flutter test          # app: widget tests and one golden
cd packages/entry_core && dart test    # domain, ~1s, no mocking framework
```

132 tests. `entry_core` runs in about a second because it has no Flutter
dependency and nothing to mock.

---

## What is real and what is faked

Deliberately narrow, and worth being explicit about rather than leaving to be
discovered:

| Piece | State |
|---|---|
| Domain: eligibility, provenance, scoring | Real, fully tested |
| `WorkoutSource` contract | Real |
| HealthKit / Health Connect implementations | **Not implemented.** `FakeWorkoutSource` serves the fixture set |
| Outbox: state machine, idempotency, backoff | Real, fully tested |
| Persistence behind the outbox | In-memory, with the drift-shaped record and a snapshot seam |
| Server | `FakeEntryServer`, deduplicating on idempotency key |
| The five screens and the seven edge states | Real, built to the Figma file |

The fake source emits the fixture list from the project's Device Testing notes:
a clean run, a leaderboard-topping half marathon, a treadmill run, an outdoor
run with no route, an unrecognised tracker, a hand-typed marathon, a duplicated
pair, and a run outside the window. Between them they produce all three
verdicts, which a test asserts — if a refactor ever collapses the fixtures to a
single verdict, the demo stops making its own argument and the suite says so.

---

## Design

Built from the Figma file. Tokens live in one place, [`app/lib/src/theme.dart`](app/lib/src/theme.dart) —
`#0a0a0b` page, `#16171a` cards, `#212429` raised, `#2a2d33` borders,
`#f5f5f4`/`#8b8d94` text, `#ccff00` accent, `#3ddc84` verified, `#ffb020`
review. Inter is bundled rather than fetched at runtime, because an
offline-first app that needs the network to render its own type would be
making the wrong point.

The file has **no red**, which turns out to settle the whole verdict language:
a review is amber, and an ineligible run is drawn at 45% opacity rather than in
an error colour. That is the right call — a run outside the window is not a
mistake the athlete made, it is a run that does not count.

### Where this departs from the file, and why

- **The bottom nav is kept.** The file draws five screens as a linear flow with
  no navigation. Shipping that literally would leave the leaderboard reachable
  only by submitting an entry.
- **A hand-typed run is rejected, not flagged.** The file marks its
  hand-entered example NEEDS REVIEW, but its own rules line says "must be
  recorded by a device, not entered by hand" — and the Product Spec dims it
  with exactly that reason. The spec wins; the mock was illustrating the amber
  state with a convenient example.
- **Seven provenance rows, not six.** Recording app and recording device are
  separate signals — an absent device is its own flag — so they get separate
  rows in the file's own row style. The summary card counts what is on screen.
- **The check rings carry a glyph.** The file's rings are empty, which leaves
  pass / flag / fail separated by hue alone.
- **States the file does not draw** — permission denied, Health Connect
  missing, empty window, read errors, the submission outcome sheets, the demo
  panel — extend the same language rather than inventing a second one.

## Architecture

```
packages/
  entry_core/      pure Dart. models, challenge rules, eligibility,
                   scoring, provenance evaluation. ZERO dependencies.
  workout_source/  abstract WorkoutSource + implementations behind it
  entry_queue/     outbox, idempotency keys, retry policy
app/               thin Flutter shell. Riverpod lives here and ONLY here.
```

Dependency direction is strictly inward. `entry_core` depends on nothing at
all — not Flutter, not `uuid`, not `collection`.

Three decisions carry most of the weight:

**Verification is provenance evaluation, not image review.** Every entry
carries structured metadata from the Health store, evaluated against
per-challenge rules that return **pass / flag / fail**. Three values, not two:
a flagged entry is still submittable, it just routes to a human. That gap is
the product argument, and it is why the Verify screen's button stays enabled on
amber and only dies on red.

**Rules are a list, not an if-chain.** Adding "no treadmill for outdoor
challenges" is a new class, not an edit to a growing conditional. Per-challenge
configuration lives on `Challenge`, so "a treadmill run is legitimate for some
challenges and disqualifying for others" is a field rather than a fork.

**The idempotency key is generated once, at entry creation.** Never on retry.
Regenerating on retry is the most common way the outbox pattern is implemented
wrong and it silently removes every guarantee the queue exists to provide.

---

## Lifting this into an existing app

Nobody merges an outside candidate's packages into production, and this section
does not pretend otherwise. The structure is evidence of how module boundaries
were thought about, not a delivery mechanism. If any of it were useful, these
are the seams.

**The domain is portable as-is.** `entry_core` is pure Dart with no
dependencies, so it can be driven from a CLI, a server, or a UI framework that
is not Flutter. It emits a plain `ChallengeEntry` and makes no assumption about
anyone's schema — persistence is the caller's problem. The whole of it is a
list of `EligibilityRule` implementations and an `EntryEvaluator` that runs
them, so adopting the model means constructing an evaluator with your own rule
list and reading the `Verdict` off the result. Nothing in it knows what a
widget is.

**State management is confined to `app/` on purpose.** Riverpod does not appear
in any of the three packages. If the house style is Bloc, `providers.dart` is
the file that gets rewritten and the domain underneath does not change by a
line — the `Outbox` already exposes a `Stream` and the source already returns
`Future`s, which is the shape both libraries want. The architecture is the
opinion here; the state library is not, and I would adopt Bloc without argument.

**The platform edge is one interface, deliberately small.** `WorkoutSource` has
four methods. Implementing it against HealthKit or Health Connect means mapping
the platform's metadata onto `Provenance`; the table for that mapping, and the
two traps that fail silently — the route being a separate query, and the
Android manifest entries that decide whether your app appears in Health
Connect's permission list at all — are documented on the interface itself.
Strava, Garmin and COROS are further implementations of the same contract
rather than changes to anything above it.

---

## The deliberate omission

**There is no server sync, and that is a scoping decision rather than an
unfinished edge.** Stating it here because unexplained absence reads as
incompleteness and explained absence reads as scoping.

What exists is the client half, complete: entries are written to an outbox
before any network call, carry a client-generated idempotency key that survives
retries and restarts, and retry on exponential backoff with jitter. What is
missing is the other end of the wire, stubbed by `FakeEntryServer`.

The case that justifies all of it is the one where the network dies *after* the
server received the request but *before* the client got the response. The
client cannot distinguish that from a failure, so it must retry, and the server
must absorb the retry silently. Without an idempotency key that posts twice —
and a duplicate on a prize leaderboard is a payout dispute, not a bug report.
It is a test:

```
test('server receives it, response is lost, client retries, and the
      leaderboard still has exactly one entry')
```

Ranking uses the server's timestamp, never the client's. A device clock is a
cheat vector, not a source of truth.

Shipping a correctly scoped local-first app plus a written sync design is
better engineering judgement than a half-working sync.

---

## Known gaps

- **iOS only, as run.** The Android toolchain on the build machine is missing
  `cmdline-tools`; nothing in the code is iOS-specific, but the Android build
  is unverified.
- **No real Health integration**, per the table above.
- **Persistence is in-memory.** The outbox record matches the drift schema
  field for field and there is a snapshot/restore seam, so "queued, killed,
  relaunched" is demonstrable — but the store itself is a list, not a database.

## Decision log

[`docs/decisions`](docs/decisions/) — five records covering state management,
persistence, package boundaries, the offline queue, and provenance as the
verification primitive, the last with a seven-signal fraud appendix.

They were written before the code, not after it, and each one carries its
rejected alternatives. [ADR-004](docs/decisions/adr-004-offline-queue-and-idempotency.md)
is the one to read if you only read one.
