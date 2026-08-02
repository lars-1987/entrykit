import 'package:entry_core/entry_core.dart';
import 'package:entry_queue/entry_queue.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workout_source/workout_source.dart';

import 'format.dart';

/// The provider graph.
///
/// Riverpod lives here and only here (ADR-001, ADR-003). Nothing below this
/// file's import list crosses into a package — if the house style is Bloc, this
/// file is what gets rewritten, and the three packages underneath it do not
/// change by a line.

// ---------------------------------------------------------------------------
// Demo controls
// ---------------------------------------------------------------------------

/// Which fixture scenario the fake source is standing in.
class DemoScenario extends Notifier<FakeScenario> {
  @override
  FakeScenario build() {
    ref.keepAlive();
    return FakeScenario.healthy;
  }

  void set(FakeScenario scenario) => state = scenario;
}

final demoScenarioProvider =
    NotifierProvider<DemoScenario, FakeScenario>(DemoScenario.new);

/// Simulated network conditions for the submit path.
class DemoNetwork extends Notifier<NetworkCondition> {
  @override
  NetworkCondition build() {
    ref.keepAlive();
    return NetworkCondition.online;
  }

  void set(NetworkCondition condition) {
    state = condition;
    ref.read(transportProvider).condition = condition;
  }
}

final networkConditionProvider =
    NotifierProvider<DemoNetwork, NetworkCondition>(DemoNetwork.new);

// ---------------------------------------------------------------------------
// Navigation
// ---------------------------------------------------------------------------

/// Which tab the shell is showing.
///
/// Held here rather than in the shell's own State so that a flow which ends
/// somewhere else — "View leaderboard" on the submission sheet, two routes
/// deep — can actually land the athlete on the leaderboard instead of on
/// whichever tab they happened to leave.
class SelectedTab extends Notifier<int> {
  static const int challenge = 0;
  static const int leaderboard = 1;

  @override
  int build() {
    ref.keepAlive();
    return challenge;
  }

  void select(int index) => state = index;
}

final selectedTabProvider = NotifierProvider<SelectedTab, int>(SelectedTab.new);

// ---------------------------------------------------------------------------
// Clock
// ---------------------------------------------------------------------------

/// Fixed at launch.
///
/// A demo whose fixtures drift relative to `DateTime.now()` between hot
/// reloads is a demo that eventually shows the wrong thing on stage.
final launchTimeProvider = Provider<DateTime>((ref) {
  ref.keepAlive();
  return DateTime.now();
});

// ---------------------------------------------------------------------------
// Challenge
// ---------------------------------------------------------------------------

/// The one hardcoded challenge: longest single run in a 7-day window.
final challengeProvider = Provider<Challenge>((ref) {
  final now = ref.watch(launchTimeProvider);
  final anchor = DateTime(now.year, now.month, now.day);

  final deadline = anchor.add(const Duration(days: 1));

  return Challenge(
    id: 'seven-day-distance',
    name: 'Seven Day Distance',
    prize: r'$2,480',
    // Outdoor only, which is what the rules say. A treadmill run is therefore
    // ineligible for this challenge — legitimate for another, which is why the
    // set lives on the challenge rather than inside a rule.
    acceptedActivityTypes: const {ActivityType.running},
    windowStart: anchor.subtract(const Duration(days: 6)),
    windowEnd: deadline,
    submissionDeadline: deadline,
    trustedSourceBundleIds: const {
      'com.strava.stravaride',
      'com.apple.health',
      'com.garmin.connect',
    },
    ruleLines: [
      'Longest single outdoor run counts.',
      'Must be recorded by a device, not entered by hand.',
      // Generated from the real deadline rather than hardcoded, so the rules
      // cannot drift away from what the app actually enforces.
      'Window closes ${formatDeadline(deadline)}.',
    ],
  );
});

// ---------------------------------------------------------------------------
// Workout source
// ---------------------------------------------------------------------------

final workoutSourceProvider = Provider<WorkoutSource>((ref) {
  return FakeWorkoutSource(
    now: ref.watch(launchTimeProvider),
    scenario: ref.watch(demoScenarioProvider),
  );
});

/// Availability and permission, together — the Connect screen needs both to
/// show the right remedy.
typedef HealthAccess = ({SourceAvailability availability, AccessStatus status});

class AccessController extends AsyncNotifier<HealthAccess> {
  @override
  Future<HealthAccess> build() async {
    final source = ref.watch(workoutSourceProvider);
    final availability = await source.availability();
    final status = await source.accessStatus();
    return (availability: availability, status: status);
  }

  /// Ask for access. Safe to call again after a denial — the athlete may have
  /// changed their mind in Settings.
  Future<void> connect() async {
    final source = ref.read(workoutSourceProvider);
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final availability = await source.availability();
      if (availability != SourceAvailability.available) {
        return (availability: availability, status: AccessStatus.notDetermined);
      }
      await source.requestAccess({ActivityType.running, ActivityType.indoorRunning});
      return (availability: availability, status: await source.accessStatus());
    });
  }
}

final accessProvider =
    AsyncNotifierProvider<AccessController, HealthAccess>(AccessController.new);

/// Whether the athlete has granted enough to read workouts.
final hasAccessProvider = Provider<bool>((ref) {
  final access = ref.watch(accessProvider).value;
  if (access == null) return false;
  return access.status == AccessStatus.granted ||
      access.status == AccessStatus.partiallyGranted;
});

// ---------------------------------------------------------------------------
// Workouts and evaluation
// ---------------------------------------------------------------------------

/// Workouts read from the source.
///
/// Queried wider than the challenge window on purpose: the Submit screen shows
/// out-of-window runs dimmed with a reason rather than silently dropping them,
/// which is the difference between "you have no runs" and "that run does not
/// count, here is why".
final workoutsProvider = FutureProvider<List<Workout>>((ref) async {
  if (!ref.watch(hasAccessProvider)) return const [];

  final source = ref.watch(workoutSourceProvider);
  final challenge = ref.watch(challengeProvider);

  return source.workoutsBetween(
    challenge.windowStart.subtract(const Duration(days: 14)),
    challenge.windowEnd,
  );
});

/// Every workout paired with its evaluation, newest first.
final evaluationsProvider = FutureProvider<List<EntryEvaluation>>((ref) async {
  final workouts = await ref.watch(workoutsProvider.future);
  final challenge = ref.watch(challengeProvider);
  final now = ref.watch(launchTimeProvider);

  final evaluator = EntryEvaluator.standard(now: now, corpus: workouts);
  return [for (final w in workouts) evaluator.evaluate(w, challenge)];
});

/// Runs inside the window that could be submitted, best first. Drives the
/// "current personal best" line on the Challenge screen.
final eligibleEvaluationsProvider = FutureProvider<List<EntryEvaluation>>((ref) async {
  final all = await ref.watch(evaluationsProvider.future);
  return all.where((e) => e.canSubmit).toList()
    ..sort((a, b) => b.workout.distance.compareTo(a.workout.distance));
});

// ---------------------------------------------------------------------------
// Outbox
// ---------------------------------------------------------------------------

final entryServerProvider = Provider<FakeEntryServer>((ref) {
  ref.keepAlive();
  return FakeEntryServer();
});

final transportProvider = Provider<FakeEntryTransport>((ref) {
  ref.keepAlive();
  return FakeEntryTransport(
    server: ref.watch(entryServerProvider),
    condition: NetworkCondition.online,
  );
});

/// Stands in for durable storage.
///
/// In the shipped design this is the drift table. Here it is a list that
/// deliberately outlives any single [Outbox] instance, which is what makes the
/// "queued, app killed, relaunched" state demonstrable rather than described:
/// a simulated relaunch throws away the queue and rebuilds it from here.
class DurableOutboxStore {
  final List<OutboxRecord> records = [];

  void save(List<OutboxRecord> updated) {
    records
      ..clear()
      ..addAll(updated);
  }
}

final durableOutboxStoreProvider = Provider<DurableOutboxStore>((ref) {
  ref.keepAlive();
  return DurableOutboxStore();
});

/// Kept alive deliberately: a queue that disappears when no widget is watching
/// it is not a queue.
final outboxProvider = Provider<Outbox>((ref) {
  ref.keepAlive();
  final store = ref.watch(durableOutboxStoreProvider);

  final outbox = Outbox(
    transport: ref.watch(transportProvider),
    restore: store.records,
  );

  // Every status transition is written through to durable storage before the
  // UI hears about it. drift would do this with a reactive query over the same
  // table; the ordering guarantee is the part that matters.
  final subscription = outbox.changes.listen(store.save);
  ref.onDispose(() {
    subscription.cancel();
    outbox.dispose();
  });

  return outbox;
});

final outboxRecordsProvider = StreamProvider<List<OutboxRecord>>((ref) {
  final outbox = ref.watch(outboxProvider);
  return outbox.changes.asBroadcastStream();
});

/// Current records, falling back to the outbox's own list before the first
/// stream event arrives.
final outboxSnapshotProvider = Provider<List<OutboxRecord>>((ref) {
  final outbox = ref.watch(outboxProvider);
  return ref.watch(outboxRecordsProvider).value ?? outbox.records;
});

final syncStatusProvider = Provider<SyncStatus>(
  (ref) => syncStatusOf(ref.watch(outboxSnapshotProvider)),
);

// ---------------------------------------------------------------------------
// Submission
// ---------------------------------------------------------------------------

/// What the Verify screen's button is doing right now.
sealed class SubmissionState {
  const SubmissionState();
}

class SubmissionIdle extends SubmissionState {
  const SubmissionIdle();
}

class SubmissionInFlight extends SubmissionState {
  const SubmissionInFlight();
}

class SubmissionQueued extends SubmissionState {
  const SubmissionQueued(this.record);
  final OutboxRecord record;
}

class SubmissionConfirmed extends SubmissionState {
  const SubmissionConfirmed(this.record);
  final OutboxRecord record;
}

class SubmissionController extends Notifier<SubmissionState> {
  @override
  SubmissionState build() {
    ref.keepAlive();
    return const SubmissionIdle();
  }

  /// Write the entry to the outbox, then try to send it.
  ///
  /// The order is the point: the entry is durable before the network is
  /// touched, so losing connectivity between those two lines costs nothing.
  Future<void> submit(EntryEvaluation evaluation) async {
    final outbox = ref.read(outboxProvider);

    // Keep the fake transport in step with whatever the demo controls say.
    ref.read(transportProvider).condition = ref.read(networkConditionProvider);

    final entry = ChallengeEntry(
      challengeId: evaluation.challenge.id,
      athleteId: currentAthleteId,
      workout: evaluation.workout,
      verdict: evaluation.verdict,
      checkSummary: {for (final c in evaluation.checks) c.id: c.verdict},
      createdAt: DateTime.now(),
    );

    final queued = outbox.enqueue(entry);
    state = const SubmissionInFlight();

    await outbox.flush();

    final settled = outbox.records.firstWhere((r) => r.id == queued.id);
    state = settled.status == OutboxStatus.confirmed
        ? SubmissionConfirmed(settled)
        : SubmissionQueued(settled);
  }

  /// Clear backoff and try everything again. Pull-to-refresh on the
  /// leaderboard.
  Future<void> retryAll() async {
    final outbox = ref.read(outboxProvider)
      ..retryNow();
    ref.read(transportProvider).condition = ref.read(networkConditionProvider);
    await outbox.flush();
  }

  void reset() => state = const SubmissionIdle();
}

/// Throw away the in-memory queue and rebuild it from durable storage.
///
/// Stands in for force-quitting the app and reopening it. Everything the
/// [Outbox] held in memory is gone; what comes back is what was written down —
/// including the idempotency key, which is the whole point.
void simulateRelaunch(WidgetRef ref) {
  ref
    ..invalidate(outboxProvider)
    ..invalidate(submissionControllerProvider);
}

final submissionControllerProvider =
    NotifierProvider<SubmissionController, SubmissionState>(SubmissionController.new);

// ---------------------------------------------------------------------------
// Leaderboard
// ---------------------------------------------------------------------------

const String currentAthleteId = 'athlete-me';

/// Seeded competitors. Fixed values so the demo is reproducible.
final _seededRows = <({String id, String name, double km, int hoursAgo})>[
  (id: 'a-marcus', name: 'Marcus T.', km: 34.2, hoursAgo: 61),
  (id: 'a-priya', name: 'Priya N.', km: 28.9, hoursAgo: 40),
  (id: 'a-dan', name: 'Dan W.', km: 24.6, hoursAgo: 88),
  (id: 'a-ash', name: 'Ash R.', km: 22.8, hoursAgo: 14),
  (id: 'a-jodie', name: 'Jodie K.', km: 19.4, hoursAgo: 33),
  (id: 'a-sam', name: 'Sam C.', km: 18.2, hoursAgo: 9),
];

/// The ranked board.
///
/// Only **confirmed** entries are ranked, because a rank is the server's
/// opinion and an unsent entry has not asked for one yet. Queued entries are
/// surfaced separately by [queuedEntryCountProvider].
final leaderboardProvider = Provider<List<LeaderboardRow>>((ref) {
  final now = ref.watch(launchTimeProvider);
  final records = ref.watch(outboxSnapshotProvider);

  final rows = <LeaderboardRow>[
    for (final seed in _seededRows)
      LeaderboardRow(
        athleteId: seed.id,
        athleteName: seed.name,
        distance: Distance.kilometres(seed.km),
        recordedAt: now.subtract(Duration(hours: seed.hoursAgo)).toUtc(),
      ),
  ];

  for (final record in records) {
    if (record.status != OutboxStatus.confirmed) continue;
    rows.add(
      LeaderboardRow(
        athleteId: currentAthleteId,
        athleteName: 'You',
        distance: record.payload.workout.distance,
        recordedAt: record.serverReceivedAt!,
        isCurrentAthlete: true,
        awaitingReview: record.payload.requiresReview,
      ),
    );
  }

  // One row per athlete: their best. Submitting a second, shorter run should
  // not push the first one off the board.
  final best = <String, LeaderboardRow>{};
  for (final row in rows) {
    final existing = best[row.athleteId];
    if (existing == null || row.distance > existing.distance) {
      best[row.athleteId] = row;
    }
  }

  return rankRows(best.values.toList());
});

/// Entries written locally but not yet acknowledged by the server.
final queuedEntryCountProvider = Provider<int>(
  (ref) => ref
      .watch(outboxSnapshotProvider)
      .where((r) => r.status != OutboxStatus.confirmed)
      .length,
);
