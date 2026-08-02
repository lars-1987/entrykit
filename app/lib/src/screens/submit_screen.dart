import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workout_source/workout_source.dart';

import '../format.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/workout_tile.dart';
import 'verify_screen.dart';

/// The athlete's runs, auto-filtered to the challenge window, with ineligible
/// runs shown dimmed and explained rather than hidden.
class SubmitScreen extends ConsumerWidget {
  const SubmitScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final evaluations = ref.watch(evaluationsProvider);
    final challenge = ref.watch(challengeProvider);

    return Scaffold(
      appBar: AppBar(leading: const BackButton()),
      body: evaluations.when(
        loading: () => const _Loading(),
        error: (error, _) => _ReadError(error: error),
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              icon: Icons.directions_run_rounded,
              title: 'No runs in this window',
              message:
                  'Nothing was recorded between ${formatDay(challenge.windowStart)} '
                  'and ${formatDay(challenge.windowEnd.subtract(const Duration(days: 1)))}.\n\n'
                  'Record a run with any tracker that writes to Apple Health, '
                  'then come back.',
              actionLabel: 'Refresh',
              onAction: () => ref.invalidate(workoutsProvider),
            );
          }

          return RefreshIndicator(
            color: Tokens.accent,
            backgroundColor: Tokens.surface,
            onRefresh: () async => ref.invalidate(workoutsProvider),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
              itemCount: list.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pick a run', style: AppText.h2),
                        SizedBox(height: 10),
                        Text(
                          'Pulled from Apple Health. Filtered to this '
                          'challenge window.',
                          style: TextStyle(
                            fontSize: 15,
                            height: 21 / 15,
                            color: Tokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final evaluation = list[index - 1];
                return WorkoutTile(
                  evaluation: evaluation,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => VerifyScreen(evaluation: evaluation),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, __) => Container(
        height: 128,
        decoration: BoxDecoration(
          color: Tokens.surface,
          borderRadius: BorderRadius.circular(Tokens.radiusMedium),
          border: Border.all(color: Tokens.border),
        ),
      ),
    );
  }
}

/// A read can fail for two reasons that need different remedies, so they get
/// different screens.
class _ReadError extends ConsumerWidget {
  const _ReadError({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (error is WorkoutSourceUnavailableException) {
      return EmptyState(
        icon: Icons.download_outlined,
        title: 'Health Connect is not installed',
        message: 'Install Health Connect and grant access to workouts.',
        actionLabel: 'Check again',
        onAction: () => ref.invalidate(accessProvider),
        tint: Tokens.flag,
      );
    }
    if (error is WorkoutAccessDeniedException) {
      return EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'No access to your workouts',
        message: 'Turn on Workouts for EntryKit in Settings, then come back.',
        actionLabel: 'Check again',
        onAction: () => ref.invalidate(accessProvider),
        tint: Tokens.flag,
      );
    }
    return EmptyState(
      icon: Icons.error_outline_rounded,
      title: 'Could not read your workouts',
      message: '$error',
      actionLabel: 'Try again',
      onAction: () => ref.invalidate(workoutsProvider),
      tint: Tokens.flag,
    );
  }
}
