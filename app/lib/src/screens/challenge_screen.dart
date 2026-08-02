import 'dart:async';

import 'package:entry_core/entry_core.dart';
import 'package:entry_queue/entry_queue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../format.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'demo_sheet.dart';
import 'submit_screen.dart';

/// "Seven Day Distance" -> "SEVEN DAY\nDISTANCE".
///
/// Breaks before the last word rather than letting a 40px line wrap wherever
/// it lands, which is how the title is set in the design.
String _twoLineTitle(String name) {
  final upper = name.toUpperCase();
  final lastSpace = upper.lastIndexOf(' ');
  return lastSpace < 0
      ? upper
      : '${upper.substring(0, lastSpace)}\n${upper.substring(lastSpace + 1)}';
}

class ChallengeScreen extends ConsumerWidget {
  const ChallengeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenge = ref.watch(challengeProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: SectionLabel('Active challenge', accent: true),
                      ),
                      DemoButton(onPressed: () => DemoSheet.show(context)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(_twoLineTitle(challenge.name), style: AppText.display),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          label: 'Prize pool',
                          value: challenge.prize,
                          valueColor: Tokens.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _CountdownTile(deadline: challenge.submissionDeadline),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionLabel('The rules'),
                        const SizedBox(height: 12),
                        for (var i = 0; i < challenge.ruleLines.length; i++) ...[
                          if (i > 0) const SizedBox(height: 12),
                          RuleBullet(challenge.ruleLines[i]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const _BestEntryCard(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
              child: FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SubmitScreen()),
                ),
                child: const Text('Submit an entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Live countdown to the submission deadline.
///
/// Ticks against the wall clock rather than the app's fixed launch time — a
/// countdown that does not move is worse than no countdown.
class _CountdownTile extends StatefulWidget {
  const _CountdownTile({required this.deadline});

  final DateTime deadline;

  @override
  State<_CountdownTile> createState() => _CountdownTileState();
}

class _CountdownTileState extends State<_CountdownTile> {
  Timer? _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = _compute();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _remaining = _compute());
    });
  }

  Duration _compute() {
    final left = widget.deadline.difference(DateTime.now().toUtc());
    return left.isNegative ? Duration.zero : left;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final closed = _remaining == Duration.zero;
    return StatTile(
      label: closed ? 'Entries' : 'Time left',
      value: closed ? 'CLOSED' : formatCountdown(_remaining),
    );
  }
}

/// The athlete's best submitted entry and its rank, or a nudge toward their
/// best eligible run if they have not entered yet.
class _BestEntryCard extends ConsumerWidget {
  const _BestEntryCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = ref.watch(outboxSnapshotProvider);
    final ranked = ref.watch(leaderboardProvider);

    final submitted = records.where((r) => r.status != OutboxStatus.failed).toList()
      ..sort(
        (a, b) => b.payload.workout.distance.compareTo(a.payload.workout.distance),
      );

    if (submitted.isNotEmpty) {
      final best = submitted.first;
      final mine = personalBest(ranked, currentAthleteId);
      final confirmed = best.status == OutboxStatus.confirmed;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: Tokens.surfaceRaised,
          borderRadius: BorderRadius.circular(Tokens.radiusLarge),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    confirmed ? 'YOUR BEST ENTRY' : 'QUEUED ENTRY',
                    style: AppText.statLabel,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    best.payload.workout.distance.formatted,
                    style: AppText.statValue.copyWith(fontSize: 24, letterSpacing: -0.48),
                  ),
                ],
              ),
            ),
            Text(
              mine == null ? '—' : '#${mine.rank}',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.56,
                color: Tokens.accent,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
    }

    final eligible = ref.watch(eligibleEvaluationsProvider);
    return eligible.maybeWhen(
      data: (list) {
        if (list.isEmpty) return const SizedBox.shrink();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            color: Tokens.surfaceRaised,
            borderRadius: BorderRadius.circular(Tokens.radiusLarge),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('YOUR LONGEST ELIGIBLE RUN', style: AppText.statLabel),
                    const SizedBox(height: 4),
                    Text(
                      list.first.workout.distance.formatted,
                      style: AppText.statValue.copyWith(
                        fontSize: 24,
                        letterSpacing: -0.48,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'NOT\nENTERED',
                textAlign: TextAlign.right,
                style: AppText.statLabel.copyWith(color: Tokens.accent, height: 1.4),
              ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
