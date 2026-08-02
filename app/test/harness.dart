import 'package:entry_queue/entry_queue.dart';
import 'package:entrykit/src/app.dart';
import 'package:entrykit/src/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_source/workout_source.dart';

/// Fixed clock. The fixtures hang off this, so every assertion below is stable.
final DateTime testNow = DateTime(2026, 8, 3, 9);

/// Starts the network provider in a chosen condition.
///
/// Overriding [transportProvider] alone is not enough: [SubmissionController]
/// re-reads [networkConditionProvider] on every submit and pushes it onto the
/// transport, because that provider is the single source of truth for network
/// state. A harness that set the transport directly would be quietly overruled
/// at the moment it mattered.
class _FixedNetwork extends DemoNetwork {
  _FixedNetwork(this.initial);

  final NetworkCondition initial;

  @override
  NetworkCondition build() {
    ref.keepAlive();
    return initial;
  }
}

/// Pump the real app with the fakes wired for zero latency.
///
/// Nothing here stubs a screen or a rule — the widgets, providers and domain
/// under test are the shipped ones. Only the clock and the two I/O edges are
/// pinned.
Future<void> pumpApp(
  WidgetTester tester, {
  FakeScenario scenario = FakeScenario.healthy,
  NetworkCondition network = NetworkCondition.online,
}) async {
  // A phone, not the 800x600 default. This app is a phone app, and a lazy
  // ListView only builds what fits — testing it at a shape that will never
  // exist tests the wrong layout.
  tester.view
    ..physicalSize = const Size(1170, 2532)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        launchTimeProvider.overrideWithValue(testNow),
        workoutSourceProvider.overrideWith(
          (ref) => FakeWorkoutSource(
            now: testNow,
            scenario: scenario,
            latency: Duration.zero,
          ),
        ),
        networkConditionProvider.overrideWith(() => _FixedNetwork(network)),
        transportProvider.overrideWith(
          (ref) => FakeEntryTransport(
            server: ref.watch(entryServerProvider),
            condition: network,
            latency: Duration.zero,
          ),
        ),
      ],
      child: const EntryKitApp(),
    ),
  );
  await settle(tester);
}

/// Stand-in for `pumpAndSettle`.
///
/// The Challenge screen runs a one-second periodic timer for the deadline
/// countdown, so `pumpAndSettle` never returns once that screen is mounted.
/// Pumping a bounded number of short frames resolves pending futures without
/// waiting on a clock that never stops.
Future<void> settle(WidgetTester tester, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Tap through the Connect screen and land on the Challenge screen.
Future<void> grantAccess(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Connect Apple Health'));
  await settle(tester);
}

/// Connect, then open the run list.
Future<void> openRunList(WidgetTester tester) async {
  await grantAccess(tester);
  await tester.tap(find.widgetWithText(FilledButton, 'Submit an entry'));
  await settle(tester);
}

/// Drag a list until [finder] has been built, then scroll it fully into view.
///
/// `scrollUntilVisible` needs a single unambiguous Scrollable and there are
/// several on screen, so the list is named explicitly. [list] defaults to the
/// page's own ListView; pass `find.byType(ListView).last` for a modal sheet,
/// which is mounted above the page.
///
/// The final `ensureVisible` matters: a lazy list builds items slightly beyond
/// the viewport, so a finder can match a widget that is still off-screen — and
/// tapping that silently misses instead of failing.
Future<void> reveal(
  WidgetTester tester,
  Finder finder, {
  Finder? list,
}) async {
  final scrollable = list ?? find.byType(ListView).first;

  for (var i = 0; i < 14 && finder.evaluate().isEmpty; i++) {
    await tester.drag(scrollable, const Offset(0, -280), warnIfMissed: false);
    await settle(tester, frames: 3);
  }
  expect(finder, findsWidgets, reason: 'never scrolled into view');

  await tester.ensureVisible(finder.first);
  await settle(tester, frames: 3);
}
