import 'package:entry_core/entry_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../format.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/verdict.dart';

/// The differentiator.
///
/// Everything in the provenance table comes from platform Health metadata and
/// none of it can be read off a screenshot. A flagged entry is still
/// submittable, it just routes to a human — that distinction is the product
/// argument, and it is why the button stays live on amber.
///
/// Eligibility is not a table here. The design puts provenance on this screen
/// and the eligibility reason in the run list, so when a run also fails an
/// eligibility rule it is surfaced as a banner above the table rather than as
/// a second section.
class VerifyScreen extends ConsumerWidget {
  const VerifyScreen({required this.evaluation, super.key});

  final EntryEvaluation evaluation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final submission = ref.watch(submissionControllerProvider);
    final workout = evaluation.workout;
    final provenance = evaluation.provenanceChecks;
    final blockedByEligibility = evaluation.eligibilityChecks
        .where((c) => c.verdict != Verdict.pass)
        .toList();

    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        children: [
          const SectionLabel('Provenance check', accent: true),
          const SizedBox(height: 14),
          Numeral(
            value: workout.distance.numeral,
            unit: 'km',
            hero: true,
            trailing: Text(
              formatDay(workout.start).toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.eyebrow,
            ),
          ),
          const SizedBox(height: 14),
          if (blockedByEligibility.isNotEmpty) ...[
            _EligibilityBanner(checks: blockedByEligibility),
            const SizedBox(height: 14),
          ],
          _CheckList(checks: provenance),
          const SizedBox(height: 14),
          VerdictSummary(
            verdict: evaluation.verdict,
            // Count what is on screen. Eligibility rules also ran, but they
            // are not in this table, and a total the reader cannot reconcile
            // with the rows above it is worse than no total.
            checkCount: provenance.length,
          ),
        ],
      ),
      bottomNavigationBar: _SubmitBar(evaluation: evaluation, submission: submission),
    );
  }
}

/// Why this run cannot be entered, when a rule outside the provenance table
/// blocks it.
class _EligibilityBanner extends StatelessWidget {
  const _EligibilityBanner({required this.checks});

  final List<EvaluatedRule> checks;

  @override
  Widget build(BuildContext context) {
    final worst = checks.fold(Verdict.pass, (acc, c) => acc.worseOf(c.verdict));
    final color = worst == Verdict.flag ? Tokens.flag : Tokens.textMuted;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Tokens.radiusSmall),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            checks.length == 1 ? 'Not eligible' : 'Not eligible',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.15,
              color: color,
            ),
          ),
          const SizedBox(height: 5),
          for (final check in checks)
            Text(check.result.explanation, style: AppText.rowSubtitle),
        ],
      ),
    );
  }
}

class _CheckList extends StatelessWidget {
  const _CheckList({required this.checks});

  final List<EvaluatedRule> checks;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Column(
        children: [
          for (final check in checks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  VerdictRing(check.verdict),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(check.label, style: AppText.rowTitle),
                        const SizedBox(height: 3),
                        Text(check.result.explanation, style: AppText.rowSubtitle),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SubmitBar extends ConsumerWidget {
  const _SubmitBar({required this.evaluation, required this.submission});

  final EntryEvaluation evaluation;
  final SubmissionState submission;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = !evaluation.canSubmit;
    final busy = submission is SubmissionInFlight;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
      child: SafeArea(
        top: false,
        child: FilledButton(
          onPressed: blocked || busy
              ? null
              : () async {
                  final navigator = Navigator.of(context);
                  await ref
                      .read(submissionControllerProvider.notifier)
                      .submit(evaluation);
                  if (!context.mounted) return;
                  await _showOutcome(context, ref);
                  if (!context.mounted) return;
                  navigator
                    ..pop()
                    ..pop();
                },
          child: busy
              ? const SizedBox(
                  width: 21,
                  height: 21,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Tokens.textMuted,
                  ),
                )
              : Text(blocked ? 'Cannot be entered' : 'Submit entry'),
        ),
      ),
    );
  }

  Future<void> _showOutcome(BuildContext context, WidgetRef ref) {
    final state = ref.read(submissionControllerProvider);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _OutcomeSheet(state: state),
    );
  }
}

/// What happened to the submission.
///
/// The queued case is not an error and is not styled as one. The entry is
/// durable on the device and will send itself; saying so plainly is the whole
/// point of having written it to the outbox first.
class _OutcomeSheet extends ConsumerWidget {
  const _OutcomeSheet({required this.state});

  final SubmissionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (icon, color, title, message) = switch (state) {
      SubmissionConfirmed(record: final r) when r.payload.requiresReview => (
          Icons.hourglass_top_rounded,
          Tokens.flag,
          'Sent for review',
          'An official will check the flagged item before this counts on the '
              'leaderboard.',
        ),
      SubmissionConfirmed() => (
          Icons.check_circle_outline_rounded,
          Tokens.pass,
          'Entry counted',
          'Auto-verified. No official had to look at it.',
        ),
      SubmissionQueued(record: final r) => (
          Icons.schedule_rounded,
          Tokens.textMuted,
          'Saved on your device',
          // Deliberately does not claim "you are offline". In the
          // dropped-response case the send may well have reached the server —
          // the client cannot tell, and copy that asserts otherwise would be
          // stating something it does not know.
          'The entry is saved on this device and will send itself when the '
              'connection is back — even if you close the app.'
              '${r.lastError == null ? '' : '\n\n${r.lastError}'}',
        ),
      _ => (
          Icons.info_outline_rounded,
          Tokens.textMuted,
          'Submitted',
          'Your entry has been recorded.',
        ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 25),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.48,
              color: Tokens.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: AppText.rowSubtitle),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () {
              // Select the tab before unwinding, so the two pops behind this
              // sheet land on the leaderboard rather than on whichever tab the
              // athlete happened to leave.
              ref
                  .read(selectedTabProvider.notifier)
                  .select(SelectedTab.leaderboard);
              Navigator.of(context).pop();
            },
            child: const Text('View leaderboard'),
          ),
        ],
      ),
    );
  }
}
