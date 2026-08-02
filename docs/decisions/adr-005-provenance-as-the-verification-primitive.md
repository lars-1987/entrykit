# ADR-005: Provenance as the verification primitive

## Status
Accepted

## Context
The current submission model accepts a screenshot from any tracker, reviewed by a human official. Cash is paid out on the result.

A screenshot carries no provenance. It cannot distinguish a recorded workout from a hand-typed one, an edited image from an original, or one athlete's activity from another's. Human review can catch obvious forgeries and cannot catch competent ones. It also scales linearly with entries, which is the constraint on the announced international rollout.

## Decision
Model verification as **provenance evaluation**, not image review. Every entry carries structured metadata from the platform Health store, evaluated against per-challenge rules that return pass / flag / fail.

## What the platform actually gives you

| Signal | HealthKit | Health Connect |
|---|---|---|
| Recording app identity | `HKSource` | `DataOrigin` |
| Recording device | `HKDevice` | device metadata |
| Manually entered flag | `HKMetadataKeyWasUserEntered` | recording method |
| GPS route presence | workout route query | route records |
| Unedited sample bounds | start / end | start / end |

A hand-typed 42km "run" is flagged by field three, instantly, with no human involved.

## Consequences
- Athletes on unsupported trackers still need a manual path, so this reduces manual review rather than eliminating it
- Rules need per-challenge configuration, since a treadmill run is legitimate for some challenges and disqualifying for others
- False positives on legitimately unusual entries need a human appeal route

## Fraud signals worth designing for (appendix)

Recorded here because the model pays real money on self-submitted evidence, which makes this a security problem rather than a product problem:

1. **Manual entry.** The floor. Caught by metadata directly.
2. **GPS spoofing.** Mock-location apps produce implausibly smooth traces. Detectable via pace variance and jerk analysis on the route.
3. **Treadmill laundering.** Indoor run relabelled as outdoor. Detectable via missing route on a distance challenge.
4. **Activity replay.** The same recorded workout submitted by multiple accounts. Detectable via route fingerprinting and source device identity.
5. **Account farming.** One athlete, several accounts, dominating a category leaderboard. Detectable via device identity reuse.
6. **Clock skew.** Device date changed to place a workout inside a closed window. Defeated by ranking on server-received time.
7. **Vehicle-assisted "runs".** Speed and cadence profiles outside human range for the claimed activity.

None of these require machine learning. They require the metadata to exist in the first place, which is the argument for direct integration.

## Note on framing
This appendix is written as "how I would think about it," not as an audit of anyone's current system. The distinction matters.
