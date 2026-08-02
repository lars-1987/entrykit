import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workout_source/workout_source.dart';

import '../providers.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'demo_sheet.dart';

/// Earn the Health permission grant.
///
/// Permission screens are where users bail. Treating this as a design problem
/// rather than a modal is itself part of the argument: the athlete is told
/// what is read, what is not, and where the data goes, before anything is
/// asked of them.
class ConnectScreen extends ConsumerWidget {
  const ConnectScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final source = ref.watch(workoutSourceProvider);

    return Scaffold(
      body: SafeArea(
        // The demo control is stacked rather than placed in a header, because
        // the denied and not-installed states are full-screen messages with no
        // header to put it in — and without it they are a dead end that can
        // only be escaped by restarting the app.
        child: Stack(
          children: [
            Positioned.fill(child: _body(context, ref, access, source)),
            Positioned(
              top: 8,
              right: 20,
              child: DemoButton(onPressed: () => DemoSheet.show(context)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<HealthAccess> access,
    WorkoutSource source,
  ) {
    return access.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Tokens.accent),
      ),
      error: (error, _) => EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Could not reach ${source.displayName}',
        message: '$error',
        actionLabel: 'Try again',
        onAction: () => ref.read(accessProvider.notifier).connect(),
        tint: Tokens.flag,
      ),
      data: (state) => switch (state.availability) {
        SourceAvailability.notInstalled => const _NotInstalled(),
        SourceAvailability.unsupported => const _Unsupported(),
        SourceAvailability.available => switch (state.status) {
            AccessStatus.denied => _Denied(source: source),
            _ => const _Pitch(),
          },
      },
    );
  }
}

class _Pitch extends ConsumerWidget {
  const _Pitch();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Step 1 of 2', accent: true),
                const SizedBox(height: 16),
                const Text('Connect your training.', style: AppText.h1),
                const SizedBox(height: 16),
                Text(
                  'EntryKit reads your workouts straight from Apple Health. '
                  'No screenshots. No waiting on a review.',
                  style: AppText.body,
                ),
                const SizedBox(height: 16),
                SectionCard(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                  child: Column(
                    children: const [
                      BulletRow(
                        title: 'Workouts only',
                        subtitle: 'Runs, rides, swims and their timestamps.',
                      ),
                      SizedBox(height: 20),
                      BulletRow(
                        title: 'Nothing else',
                        subtitle: 'No weight, heart rate, sleep or clinical records.',
                      ),
                      SizedBox(height: 20),
                      BulletRow(
                        title: 'Stays on device',
                        subtitle: 'Nothing leaves your phone until you submit an entry.',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Column(
            children: [
              FilledButton(
                onPressed: () => ref.read(accessProvider.notifier).connect(),
                child: const Text('Connect Apple Health'),
              ),
              const SizedBox(height: 16),
              Text(
                'You can disconnect at any time in Settings.',
                style: AppText.rowSubtitle.copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Permission denied. The remedy is Settings, not another prompt — asking
/// again in-app does nothing on either platform once the athlete has said no.
class _Denied extends ConsumerWidget {
  const _Denied({required this.source});

  final WorkoutSource source;

  @override
  Widget build(BuildContext context, WidgetRef ref) => EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'No access to ${source.displayName}',
        message:
            'EntryKit cannot read your workouts, so there is nothing to enter '
            'into a challenge.\n\nTurn on Workouts for EntryKit in '
            'Settings → Privacy & Security → Health, then come back.',
        actionLabel: 'Check again',
        onAction: () => ref.read(accessProvider.notifier).connect(),
        tint: Tokens.flag,
      );
}

/// Android below 14 without the Health Connect APK. A permission prompt here
/// would be the wrong remedy entirely.
class _NotInstalled extends ConsumerWidget {
  const _NotInstalled();

  @override
  Widget build(BuildContext context, WidgetRef ref) => EmptyState(
        icon: Icons.download_outlined,
        title: 'Health Connect is not installed',
        message:
            'On Android 13 and below, Health Connect is a separate app. Install '
            'it, grant EntryKit access to workouts, then come back.',
        actionLabel: 'Open Play Store',
        onAction: () => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Would deep-link to Health Connect on a real device.'),
          ),
        ),
        secondaryLabel: 'Check again',
        onSecondary: () => ref.invalidate(accessProvider),
        tint: Tokens.flag,
      );
}

class _Unsupported extends StatelessWidget {
  const _Unsupported();

  @override
  Widget build(BuildContext context) => const EmptyState(
        icon: Icons.phonelink_erase_outlined,
        title: 'No Health store on this device',
        message:
            'EntryKit reads workouts from Apple Health or Health Connect. '
            'Neither is available here.',
      );
}
