import 'package:entry_core/entry_core.dart';
import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';
import 'common.dart';
import 'verdict.dart';

/// One row in the run list.
///
/// Three states, as drawn:
///
/// * **pass** — surface card, standard border, source app in muted text.
/// * **flag** — amber border, a NEEDS REVIEW pill beside the date, and the
///   reason in amber where the source app would sit.
/// * **fail** — page-coloured card at 45% opacity. Not red: an ineligible run
///   is not an error, it is a run that does not count, and the reason still
///   reads plainly.
///
/// Ineligible runs are shown rather than hidden. "You have no runs" and "that
/// run does not count, here is why" are different messages, and only one of
/// them is true.
class WorkoutTile extends StatelessWidget {
  const WorkoutTile({required this.evaluation, required this.onTap, super.key});

  final EntryEvaluation evaluation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final workout = evaluation.workout;
    final verdict = evaluation.verdict;
    final blocked = verdict == Verdict.fail;
    final flagged = verdict == Verdict.flag;

    final card = Material(
      color: blocked ? Tokens.bg : Tokens.surface,
      borderRadius: BorderRadius.circular(Tokens.radiusMedium),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Tokens.radiusMedium),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Tokens.radiusMedium),
            border: Border.all(color: flagged ? Tokens.flag : Tokens.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatDay(workout.start).toUpperCase(),
                      style: AppText.eyebrow,
                    ),
                  ),
                  if (flagged) const ReviewPill(),
                ],
              ),
              const SizedBox(height: 10),
              Numeral(
                value: workout.distance.numeral,
                unit: 'km',
                color: blocked ? Tokens.textMuted : null,
                trailing: Text(
                  '${formatDuration(workout.duration)}   '
                  '${formatPace(workout.pace)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                evaluation.dimReason ?? workout.provenance.sourceName,
                style: AppText.metaSmall.copyWith(
                  color: flagged ? Tokens.flag : Tokens.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return blocked ? Opacity(opacity: Tokens.dimmedOpacity, child: card) : card;
  }
}
