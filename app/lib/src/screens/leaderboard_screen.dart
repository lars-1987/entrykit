import 'package:entry_core/entry_core.dart';
import 'package:entry_queue/entry_queue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../format.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'demo_sheet.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(leaderboardProvider);
    final status = ref.watch(syncStatusProvider);
    final queued = ref.watch(queuedEntryCountProvider);
    final now = ref.watch(launchTimeProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: Tokens.accent,
          backgroundColor: Tokens.surface,
          onRefresh: () => ref.read(submissionControllerProvider.notifier).retryAll(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
            children: [
              Row(
                children: [
                  const Expanded(child: SectionLabel('Seven day distance')),
                  DemoButton(onPressed: () => DemoSheet.show(context)),
                ],
              ),
              const SizedBox(height: 8),
              const Text('Leaderboard', style: AppText.h2),
              const SizedBox(height: 12),
              if (queued > 0) ...[
                DotBanner(
                  color: status == SyncStatus.failed ? Tokens.flag : Tokens.flag,
                  message: status == SyncStatus.failed
                      ? '$queued ${queued == 1 ? 'entry' : 'entries'} could not be '
                          'sent. Saved on this device.'
                      : '${queued == 1 ? 'Entry' : '$queued entries'} queued. It '
                          'will send itself when you reconnect.',
                  action: TextButton(
                    onPressed: () =>
                        ref.read(submissionControllerProvider.notifier).retryAll(),
                    child: const Text('Retry'),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Text(
                'Standings last updated ${formatRelative(now.subtract(const Duration(minutes: 41)), now)}',
                style: AppText.metaSmall,
              ),
              const SizedBox(height: 14),
              // Says what the number is. Without this the challenge title
              // reads as a weekly total, and an athlete who submits a second,
              // shorter run reasonably expects it to add up.
              Row(
                children: [
                  const Expanded(child: SectionLabel('Athlete')),
                  const SectionLabel('Longest run'),
                ],
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                _Row(row: rows[i]),
              ],
              const SizedBox(height: 16),
              Text(
                personalBest(rows, currentAthleteId) == null
                    ? 'You have not entered yet.'
                    : 'Ranked on each athlete’s longest single run, not their '
                        'weekly total. Ties go to whoever submitted first.',
                textAlign: TextAlign.center,
                style: AppText.metaSmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One standing.
///
/// The athlete's own row is a solid accent block with dark text, as drawn —
/// not a tinted outline. It should be findable without reading.
class _Row extends StatelessWidget {
  const _Row({required this.row});

  final LeaderboardRow row;

  @override
  Widget build(BuildContext context) {
    final me = row.isCurrentAthlete;
    final onRow = me ? Tokens.onAccent : Tokens.text;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: me ? Tokens.accent : Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusSmall),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 22,
            child: Text(
              '${row.rank}',
              textAlign: TextAlign.center,
              style: AppText.rankNumber.copyWith(
                color: me ? Tokens.onAccent : Tokens.textMuted,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    row.athleteName,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.rankName.copyWith(
                      color: onRow,
                      fontWeight: me ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                if (row.awaitingReview) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.hourglass_top_rounded,
                    size: 13,
                    color: me ? Tokens.onAccent : Tokens.flag,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 14),
          Text(
            row.distance.formatted,
            style: AppText.rankValue.copyWith(color: onRow),
          ),
        ],
      ),
    );
  }
}
