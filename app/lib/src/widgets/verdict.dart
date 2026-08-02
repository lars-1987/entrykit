import 'package:entry_core/entry_core.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// The design's three states.
///
/// `pass` is the green ring, `flag` is amber, and `fail` is expressed by
/// dimming rather than by a colour of its own — the file contains no red, and
/// an ineligible run is not an error the athlete made.
Color verdictColor(Verdict verdict) => switch (verdict) {
      Verdict.pass => Tokens.pass,
      Verdict.flag => Tokens.flag,
      Verdict.fail => Tokens.textMuted,
    };

IconData verdictIcon(Verdict verdict) => switch (verdict) {
      Verdict.pass => Icons.check_rounded,
      Verdict.flag => Icons.priority_high_rounded,
      Verdict.fail => Icons.remove_rounded,
    };

String verdictHeadline(Verdict verdict) => switch (verdict) {
      Verdict.pass => 'Auto-verified',
      Verdict.flag => 'Needs review',
      Verdict.fail => 'Not eligible',
    };

String verdictSubhead(Verdict verdict, int checkCount) => switch (verdict) {
      Verdict.pass => 'All $checkCount checks passed. This entry goes straight to the '
          'leaderboard without an official reviewing it.',
      Verdict.flag => 'An official will review the flagged check before this counts '
          'on the leaderboard.',
      Verdict.fail => 'This run cannot be entered into the challenge.',
    };

/// The check marker beside a provenance row.
///
/// Geometry is the design's exported ellipse: a 22px circle with a 1.5px
/// stroke over an 18%-opacity fill of the same colour. The glyph inside is an
/// addition — the file's rings are empty, which would leave the three states
/// separated by hue alone.
class VerdictRing extends StatelessWidget {
  const VerdictRing(this.verdict, {this.size = 22, super.key});

  final Verdict verdict;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = verdictColor(verdict);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.5),
      ),
      child: Icon(verdictIcon(verdict), size: size * 0.55, color: color),
    );
  }
}

/// The "NEEDS REVIEW" pill from the run list.
class ReviewPill extends StatelessWidget {
  const ReviewPill({this.label = 'NEEDS REVIEW', this.color = Tokens.flag, super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(Tokens.radiusPill),
        ),
        child: Text(label, style: AppText.pill.copyWith(color: color)),
      );
}

/// The summary card at the foot of Verify.
///
/// Tinted 12% over a 40% border, as drawn for the verified state; the same
/// shape carries the amber review state.
class VerdictSummary extends StatelessWidget {
  const VerdictSummary({
    required this.verdict,
    required this.checkCount,
    super.key,
  });

  final Verdict verdict;
  final int checkCount;

  @override
  Widget build(BuildContext context) {
    final color = verdictColor(verdict);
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
            verdictHeadline(verdict),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.15,
            ).copyWith(color: color),
          ),
          const SizedBox(height: 5),
          Text(
            verdictSubhead(verdict, checkCount),
            style: AppText.rowSubtitle.copyWith(height: 18 / 13),
          ),
        ],
      ),
    );
  }
}
