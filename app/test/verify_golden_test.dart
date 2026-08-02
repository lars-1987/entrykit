@Tags(['golden'])
library;

import 'package:entrykit/src/screens/verify_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

/// One golden, on the screen that carries the argument.
///
/// Inter is loaded first so this records the real thing rather than the test
/// runner's fallback glyphs — the point is to catch a regression in the
/// provenance table's layout and type, and boxes would catch neither.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Inter');
    for (final path in const [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
    ]) {
      loader.addFont(rootBundle.load(path));
    }
    await loader.load();
  });

  testWidgets('Verify screen — clean run', (tester) async {
    await pumpApp(tester);
    await openRunList(tester);

    await tester.tap(find.text('5.0'));
    await settle(tester);

    expect(find.byType(VerifyScreen), findsOneWidget);

    await expectLater(
      find.byType(VerifyScreen),
      matchesGoldenFile('goldens/verify_clean_run.png'),
    );
  });
}
