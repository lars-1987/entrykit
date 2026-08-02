import 'package:entry_queue/entry_queue.dart';
import 'package:entrykit/src/screens/challenge_screen.dart';
import 'package:entrykit/src/screens/connect_screen.dart';
import 'package:entrykit/src/screens/leaderboard_screen.dart';
import 'package:entrykit/src/screens/submit_screen.dart';
import 'package:entrykit/src/screens/verify_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_source/workout_source.dart';

import 'harness.dart';

void main() {
  group('Connect', () {
    testWidgets('states what is read and what is not, before asking',
        (tester) async {
      await pumpApp(tester);

      expect(find.text('STEP 1 OF 2'), findsOneWidget);
      expect(find.text('Connect your training.'), findsOneWidget);
      expect(find.text('Workouts only'), findsOneWidget);
      expect(find.text('Nothing else'), findsOneWidget);
      expect(find.text('Stays on device'), findsOneWidget);
      expect(
        find.text('No weight, heart rate, sleep or clinical records.'),
        findsOneWidget,
      );
      expect(
        find.text('Nothing leaves your phone until you submit an entry.'),
        findsOneWidget,
      );
    });

    testWidgets('granting access moves on to the challenge', (tester) async {
      await pumpApp(tester);
      await grantAccess(tester);

      expect(find.byType(ConnectScreen), findsNothing);
      expect(find.byType(ChallengeScreen), findsOneWidget);
    });
  });

  group('Challenge', () {
    testWidgets('shows the title over two lines, prize and countdown',
        (tester) async {
      await pumpApp(tester);
      await grantAccess(tester);

      expect(find.text('ACTIVE CHALLENGE'), findsOneWidget);
      expect(find.text('SEVEN DAY\nDISTANCE'), findsOneWidget);
      expect(find.text('PRIZE POOL'), findsOneWidget);
      expect(find.text(r'$2,480'), findsOneWidget);
      expect(find.text('TIME LEFT'), findsOneWidget);
    });

    testWidgets('rules read as the design writes them', (tester) async {
      await pumpApp(tester);
      await grantAccess(tester);

      expect(find.text('THE RULES'), findsOneWidget);
      expect(find.text('Longest single outdoor run counts.'), findsOneWidget);
      expect(
        find.text('Must be recorded by a device, not entered by hand.'),
        findsOneWidget,
      );
      // Generated from the real deadline, not hardcoded.
      expect(find.textContaining('Window closes '), findsOneWidget);
    });

    testWidgets('points at the best eligible run before anything is entered',
        (tester) async {
      await pumpApp(tester);
      await grantAccess(tester);

      await reveal(tester, find.text('YOUR LONGEST ELIGIBLE RUN'));
      expect(find.text('21.1 km'), findsOneWidget);
    });
  });

  group('Submit — the run list', () {
    testWidgets('lists runs under the design heading', (tester) async {
      await pumpApp(tester);
      await openRunList(tester);

      expect(find.byType(SubmitScreen), findsOneWidget);
      expect(find.text('Pick a run'), findsOneWidget);
      expect(
        find.text('Pulled from Apple Health. Filtered to this challenge window.'),
        findsOneWidget,
      );
      // The distance numeral and its unit are separate, as drawn.
      expect(find.text('5.0'), findsOneWidget);
      expect(find.text('km'), findsWidgets);
    });

    testWidgets('shows ineligible runs dimmed with the reason, not hidden',
        (tester) async {
      await pumpApp(tester);
      await openRunList(tester);

      await reveal(tester, find.text('Entered by hand'));
      expect(find.text('Entered by hand'), findsOneWidget);

      await reveal(tester, find.text('Outside window'));
      expect(find.text('Outside window'), findsOneWidget);
    });

    testWidgets('a treadmill run is ineligible for an outdoor challenge',
        (tester) async {
      // The rules say "longest single outdoor run counts", so the app has to
      // mean it. This is the eligibility path the design's copy implies.
      await pumpApp(tester);
      await openRunList(tester);

      await reveal(tester, find.text('Wrong activity'));
      expect(find.text('Wrong activity'), findsOneWidget);
    });

    testWidgets('a flagged run carries the review pill', (tester) async {
      await pumpApp(tester);
      await openRunList(tester);

      await reveal(tester, find.text('NEEDS REVIEW'));
      expect(find.text('NEEDS REVIEW'), findsWidgets);
    });

    testWidgets('surfaces duplicates', (tester) async {
      await pumpApp(tester);
      await openRunList(tester);

      await reveal(tester, find.text('Duplicate'));
      expect(find.text('Duplicate'), findsWidgets);
    });
  });

  group('Verify — the differentiator', () {
    testWidgets('a clean run passes every check and can be submitted',
        (tester) async {
      await pumpApp(tester);
      await openRunList(tester);

      await tester.tap(find.text('5.0'));
      await settle(tester);

      expect(find.byType(VerifyScreen), findsOneWidget);

      // The pushed route keeps the run list mounted underneath, so assertions
      // are scoped to this screen rather than the whole tree.
      Finder onVerify(String text) => find.descendant(
            of: find.byType(VerifyScreen),
            matching: find.text(text),
          );

      expect(onVerify('PROVENANCE CHECK'), findsOneWidget);
      expect(onVerify('Recording app'), findsOneWidget);
      expect(onVerify('Recording device'), findsOneWidget);
      expect(onVerify('Recording method'), findsOneWidget);
      expect(onVerify('GPS route'), findsOneWidget);
      expect(onVerify('Timestamps'), findsOneWidget);
      expect(onVerify('Duplicate check'), findsOneWidget);
      expect(onVerify('Pace plausibility'), findsOneWidget);
      expect(onVerify('Device recorded, not hand entered'), findsOneWidget);
      expect(onVerify('No overlapping entry found'), findsOneWidget);

      await reveal(tester, onVerify('Auto-verified'));
      expect(onVerify('Auto-verified'), findsOneWidget);

      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Submit entry'),
      );
      expect(button.onPressed, isNotNull);
    });

    testWidgets('a hand-typed run fails and the button is disabled',
        (tester) async {
      await pumpApp(tester);
      await openRunList(tester);

      await tester.tap(find.text('42.2'));
      await settle(tester);

      expect(
        find.text('Entered by hand. This challenge requires a recorded workout.'),
        findsWidgets,
      );

      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Cannot be entered'),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets(
      'a flagged run is submittable and says a human will look at it',
      (tester) async {
        // The product argument in one assertion: amber does not block.
        await pumpApp(tester);
        await openRunList(tester);

        await reveal(tester, find.text('12.0'));
        await tester.tap(find.text('12.0'));
        await settle(tester);

        // The summary card sits below the provenance table.
        await reveal(
          tester,
          find.descendant(
            of: find.byType(VerifyScreen),
            matching: find.text('Needs review'),
          ),
        );

        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Submit entry'),
        );
        expect(button.onPressed, isNotNull);
      },
    );

    testWidgets('an ineligible run explains itself in a banner', (tester) async {
      // The design has no eligibility table; the reason is surfaced above the
      // provenance rows instead of being dropped.
      await pumpApp(tester);
      await openRunList(tester);

      await reveal(tester, find.text('10.0'));
      await tester.tap(find.text('10.0'));
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(VerifyScreen),
          matching: find.text('Not eligible'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Started before the window opened.'),
        findsOneWidget,
      );
    });
  });

  group('Submitting', () {
    Future<void> submitHalfMarathon(WidgetTester tester) async {
      await openRunList(tester);
      await reveal(tester, find.text('21.1'));
      await tester.tap(find.text('21.1'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Submit entry'));
      await settle(tester);
    }

    testWidgets('online, the entry is confirmed and lands on the leaderboard',
        (tester) async {
      await pumpApp(tester);
      await submitHalfMarathon(tester);

      expect(find.text('Entry counted'), findsOneWidget);
      expect(
        find.text('Auto-verified. No official had to look at it.'),
        findsOneWidget,
      );

      // "View leaderboard" must actually land on the leaderboard, not on
      // whichever tab was last open.
      await tester.tap(find.widgetWithText(FilledButton, 'View leaderboard'));
      await settle(tester);

      expect(find.byType(ChallengeScreen), findsNothing);
      expect(find.byType(LeaderboardScreen), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('21.1 km'), findsOneWidget);
      // Slots between Ash R. and Jodie K., exactly as the design draws it.
      expect(find.text('Marcus T.'), findsOneWidget);
      expect(find.text('Jodie K.'), findsOneWidget);
      // The metric is named, so the challenge title cannot be read as a
      // weekly total.
      expect(find.text('LONGEST RUN'), findsOneWidget);
    });

    testWidgets('offline, the entry is queued rather than lost', (tester) async {
      await pumpApp(tester, network: NetworkCondition.offline);
      await submitHalfMarathon(tester);

      expect(find.text('Saved on your device'), findsOneWidget);
      expect(find.textContaining('will send itself'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'View leaderboard'));
      await settle(tester);

      expect(find.byType(LeaderboardScreen), findsOneWidget);
      expect(find.textContaining('queued'), findsOneWidget);
      expect(
        find.text('You'),
        findsNothing,
        reason: 'an unsent entry has no rank yet',
      );
    });
  });

  group('the seven states the spec calls non-optional', () {
    testWidgets('1 — zero workouts in the window', (tester) async {
      await pumpApp(tester, scenario: FakeScenario.empty);
      await openRunList(tester);

      expect(find.text('No runs in this window'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Refresh'), findsOneWidget);
    });

    testWidgets('2 — permission denied points at Settings, not another prompt',
        (tester) async {
      await pumpApp(tester, scenario: FakeScenario.permissionDenied);
      await tester.tap(find.widgetWithText(FilledButton, 'Connect Apple Health'));
      await settle(tester);

      expect(find.text('No access to Apple Health'), findsOneWidget);
      expect(find.textContaining('Settings'), findsWidgets);
    });

    testWidgets('3 — a partial grant still works', (tester) async {
      await pumpApp(tester, scenario: FakeScenario.partialGrant);
      await openRunList(tester);

      expect(find.byType(SubmitScreen), findsOneWidget);
      expect(find.text('5.0'), findsOneWidget);
    });

    testWidgets('4 — Health Connect missing offers an install, not a prompt',
        (tester) async {
      await pumpApp(tester, scenario: FakeScenario.notInstalled);

      expect(find.text('Health Connect is not installed'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Open Play Store'), findsOneWidget);
    });

    // 5 (offline at submit) and 7 (rejected by eligibility rules) are covered
    // above, in 'Submitting' and 'Verify' respectively.

    testWidgets('6 — queued, app killed, relaunched: the entry survives',
        (tester) async {
      await pumpApp(tester, network: NetworkCondition.offline);
      await openRunList(tester);
      await reveal(tester, find.text('21.1'));
      await tester.tap(find.text('21.1'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Submit entry'));
      await settle(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'View leaderboard'));
      await settle(tester);

      // Kill and relaunch, from the demo panel.
      await tester.tap(find.byIcon(Icons.tune_rounded));
      await settle(tester);

      // The queue panel is at the bottom of the sheet, past what a lazy list
      // builds — so it has to be scrolled to inside the sheet's own ListView,
      // not the leaderboard's underneath it.
      final relaunch = find.widgetWithText(OutlinedButton, 'Simulate relaunch');
      await reveal(tester, relaunch, list: find.byType(ListView).last);
      await tester.tap(relaunch);
      await settle(tester);

      expect(find.textContaining('1 record'), findsOneWidget);
      expect(find.textContaining('key '), findsOneWidget);
      expect(
        find.textContaining('came back with their idempotency keys'),
        findsOneWidget,
      );
    });
  });
}
