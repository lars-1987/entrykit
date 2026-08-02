import 'package:flutter/material.dart';

import '../theme.dart';

/// Bordered surface. The card shape used throughout the design.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.borderColor,
    this.radius = Tokens.radiusLarge,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: color ?? Tokens.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: borderColor ?? Tokens.border),
        ),
        child: child,
      );
}

/// Muted uppercase section label.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {this.accent = false, super.key});

  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: accent ? AppText.eyebrowAccent : AppText.eyebrow,
      );
}

/// A label-over-value tile. "PRIZE POOL / $2,480".
class StatTile extends StatelessWidget {
  const StatTile({
    required this.label,
    required this.value,
    this.valueColor,
    super.key,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.radiusSmall),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: AppText.statLabel),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: AppText.statValue.copyWith(color: valueColor),
              ),
            ),
          ],
        ),
      );
}

/// A large numeral with its unit set small and baseline-aligned beside it, and
/// optional trailing meta. The design's signature figure treatment.
class Numeral extends StatelessWidget {
  const Numeral({
    required this.value,
    required this.unit,
    this.trailing,
    this.hero = false,
    this.color,
    super.key,
  });

  final String value;
  final String unit;
  final Widget? trailing;
  final bool hero;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final numeralStyle = hero ? AppText.numeralHero : AppText.numeralLarge;
    final unitStyle = hero ? AppText.unitHero : AppText.unit;

    return Row(
      // The numeral and its unit sit on a shared baseline; the trailing meta
      // is aligned to the bottom of that group rather than participating in
      // the baseline, so it can be given the remaining width and shrink
      // instead of overflowing.
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: numeralStyle.copyWith(color: color)),
            const SizedBox(width: 6),
            Text(unit, style: unitStyle),
          ],
        ),
        const SizedBox(width: 12),
        if (trailing != null)
          Expanded(
            child: Padding(
              // Sit the meta on the numeral's baseline rather than its
              // descender line.
              padding: EdgeInsets.only(bottom: hero ? 10 : 8),
              child: Align(alignment: Alignment.centerRight, child: trailing),
            ),
          ),
      ],
    );
  }
}

/// Tinted banner with a leading dot. Used for the queued-entry notice.
class DotBanner extends StatelessWidget {
  const DotBanner({
    required this.message,
    required this.color,
    this.action,
    super.key,
  });

  final String message;
  final Color color;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Tokens.radiusBanner),
        ),
        child: Row(
          children: [
            // 8px solid dot, as exported.
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 13,
                  height: 17 / 13,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
            ),
            if (action != null) action!,
          ],
        ),
      );
}

/// A bullet row from the "what we read" card: tinted dot, title, subtitle.
class BulletRow extends StatelessWidget {
  const BulletRow({
    required this.title,
    required this.subtitle,
    this.color = Tokens.pass,
    super.key,
  });

  final String title;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 20px circle at 16% opacity, as exported.
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.check_rounded, size: 12, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 20 / 15,
                    fontWeight: FontWeight.w600,
                    color: Tokens.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 19 / 14,
                    color: Tokens.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

/// Accent square bullet used by the rules list.
class RuleBullet extends StatelessWidget {
  const RuleBullet(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 4,
            margin: const EdgeInsets.only(top: 8),
            decoration: BoxDecoration(
              color: Tokens.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppText.bodyTight)),
        ],
      );
}

/// Full-screen message with an optional action.
///
/// Every empty and error state routes through this, so none of them can end up
/// as a bare spinner that never resolves. The design does not draw these
/// states; the language is extended from it.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.tint,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final color = tint ?? Tokens.textMuted;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: Tokens.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center, style: AppText.rowSubtitle),
            if (actionLabel != null) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: 220,
                child: FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ),
            ],
            if (secondaryLabel != null) ...[
              const SizedBox(height: 4),
              TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Opens the demo panel. Sits in each screen's header.
class DemoButton extends StatelessWidget {
  const DemoButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        tooltip: 'Demo controls',
        visualDensity: VisualDensity.compact,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 32, height: 32),
        icon: const Icon(Icons.tune_rounded, size: 18, color: Tokens.textMuted),
      );
}

/// Label on the left, value on the right.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {this.valueColor, super.key});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(label, style: AppText.rowSubtitle)),
            const SizedBox(width: 16),
            Text(
              value,
              textAlign: TextAlign.right,
              style: AppText.meta.copyWith(color: valueColor ?? Tokens.text),
            ),
          ],
        ),
      );
}
