import 'package:entry_queue/entry_queue.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workout_source/workout_source.dart';

import '../providers.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Runtime switches for the states the Product Spec calls non-optional.
///
/// Those seven states are where demos die, so they are reachable in two taps
/// rather than by rebuilding with a flag flipped. This panel is the demo
/// harness — it is not part of the product and is not in the design file; in a
/// real build it would sit behind a debug flag.
class DemoSheet extends ConsumerWidget {
  const DemoSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const DemoSheet(),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scenario = ref.watch(demoScenarioProvider);
    final network = ref.watch(networkConditionProvider);
    final records = ref.watch(outboxSnapshotProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.92,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
        children: [
          const Text('Demo controls', style: AppText.h2),
          const SizedBox(height: 8),
          Text(
            'The states the spec calls non-optional, reachable without a rebuild.',
            style: AppText.rowSubtitle,
          ),
          const SizedBox(height: 22),
          const SectionLabel('Health data'),
          const SizedBox(height: 10),
          for (final option in FakeScenario.values)
            _Choice(
              title: option.label,
              subtitle: option.description,
              selected: scenario == option,
              onTap: () {
                ref.read(demoScenarioProvider.notifier).set(option);
                // The source is rebuilt, so permission has to be asked again.
                ref.invalidate(accessProvider);
                Navigator.of(context).pop();
              },
            ),
          const SizedBox(height: 22),
          const SectionLabel('Network'),
          const SizedBox(height: 10),
          for (final option in NetworkCondition.values)
            _Choice(
              title: option.label,
              subtitle: option.description,
              selected: network == option,
              highlight: option == NetworkCondition.droppedResponse,
              onTap: () => ref.read(networkConditionProvider.notifier).set(option),
            ),
          const SizedBox(height: 22),
          const SectionLabel('Queue'),
          const SizedBox(height: 10),
          _QueuePanel(records: records),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.highlight = false,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = highlight ? Tokens.flag : Tokens.accent;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? accent.withValues(alpha: 0.1) : Tokens.surface,
        borderRadius: BorderRadius.circular(Tokens.radiusSmall),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Tokens.radiusSmall),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Tokens.radiusSmall),
              border: Border.all(
                color: selected ? accent.withValues(alpha: 0.45) : Tokens.border,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppText.rankName.copyWith(
                          color: selected ? accent : Tokens.text,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: AppText.rowSubtitle),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_rounded, size: 18, color: accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Live view of the outbox, plus the simulated relaunch.
class _QueuePanel extends ConsumerStatefulWidget {
  const _QueuePanel({required this.records});

  final List<OutboxRecord> records;

  @override
  ConsumerState<_QueuePanel> createState() => _QueuePanelState();
}

class _QueuePanelState extends ConsumerState<_QueuePanel> {
  /// A correct relaunch looks like nothing happened, which is indistinguishable
  /// from the button doing nothing. This says so explicitly.
  bool _relaunched = false;

  @override
  Widget build(BuildContext context) {
    final records = widget.records;
    final status = syncStatusOf(records);

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  records.isEmpty
                      ? 'Queue is empty'
                      : '${records.length} ${records.length == 1 ? 'record' : 'records'}',
                  style: AppText.rankName.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              _StatusChip(status),
            ],
          ),
          if (records.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final record in records) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            record.payload.workout.distance.formatted,
                            style: AppText.rankValue,
                          ),
                        ),
                        Text(
                          '${record.status.name} · ${record.attempts} '
                          '${record.attempts == 1 ? 'attempt' : 'attempts'}',
                          style: AppText.rowSubtitle,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'key ${record.idempotencyKey.substring(0, 8)}…',
                      style: AppText.meta.copyWith(color: Tokens.textMuted),
                    ),
                    if (record.lastError != null)
                      Text(
                        record.lastError!,
                        style: AppText.rowSubtitle.copyWith(color: Tokens.flag),
                      ),
                  ],
                ),
              ),
            ],
          ],
          if (_relaunched) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.restart_alt_rounded, size: 15, color: Tokens.pass),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Queue rebuilt from durable storage. The rows above came '
                    'back with their idempotency keys and attempt counts '
                    'intact — nothing was regenerated.',
                    style: AppText.rowSubtitle.copyWith(color: Tokens.pass),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: records.isEmpty
                      ? null
                      : () {
                          simulateRelaunch(ref);
                          // A SnackBar here would render behind this sheet,
                          // where nobody would see it.
                          setState(() => _relaunched = true);
                        },
                  child: const Text('Simulate relaunch'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: records.isEmpty
                      ? null
                      : () =>
                          ref.read(submissionControllerProvider.notifier).retryAll(),
                  child: const Text('Retry now'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'A relaunch drops everything held in memory. What comes back is '
            'what was written down — including the idempotency key, so the '
            'server still deduplicates the retry.',
            style: AppText.rowSubtitle,
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final SyncStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      SyncStatus.synced => Tokens.pass,
      SyncStatus.syncing => Tokens.accent,
      SyncStatus.queued => Tokens.textMuted,
      SyncStatus.retrying => Tokens.flag,
      SyncStatus.failed => Tokens.flag,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        status.label.toUpperCase(),
        style: AppText.pill.copyWith(color: color, fontSize: 10),
      ),
    );
  }
}
