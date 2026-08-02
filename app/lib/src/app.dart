import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'screens/challenge_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'theme.dart';

class EntryKitApp extends StatelessWidget {
  const EntryKitApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'EntryKit',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const _Root(),
      );
}

/// Connect until there is access, then the app.
class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasAccess = ref.watch(hasAccessProvider);
    return hasAccess ? const _HomeShell() : const ConnectScreen();
  }
}

class _HomeShell extends ConsumerStatefulWidget {
  const _HomeShell();

  @override
  ConsumerState<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<_HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final queued = ref.watch(queuedEntryCountProvider);

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [ChallengeScreen(), LeaderboardScreen()],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Tokens.border)),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          backgroundColor: Tokens.bg,
          surfaceTintColor: Colors.transparent,
          indicatorColor: Tokens.accent.withValues(alpha: 0.16),
          height: 64,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events_rounded, color: Tokens.accent),
              label: 'Challenge',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: queued > 0,
                backgroundColor: Tokens.flag,
                textColor: Tokens.onAccent,
                label: Text('$queued'),
                child: const Icon(Icons.leaderboard_outlined),
              ),
              selectedIcon: const Icon(
                Icons.leaderboard_rounded,
                color: Tokens.accent,
              ),
              label: 'Leaderboard',
            ),
          ],
        ),
      ),
    );
  }
}
