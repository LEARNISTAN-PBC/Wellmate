import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wellmate/features/gentleMovement/gentleMovementCatalog.dart';
import 'package:wellmate/features/gentleMovement/gentleMovementHubPage.dart';
import 'package:wellmate/features/gentleMovement/gentleMovementSafetyPage.dart';
import 'package:wellmate/features/gentleMovement/gentleMovementSessionPage.dart';
import 'package:wellmate/l10n/app_localizations.dart';

/// Renders each screen at phone size in every language; any overflow fails the test.
Widget _app(Widget home, String lang) => MaterialApp(
      locale: Locale(lang),
      supportedLocales: const [Locale('en'), Locale('fa'), Locale('ps')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'gm_safety_level': 0}));

  // shortcut: Pashto skipped because Flutter's Cupertino localizations have no 'ps'
  // (app-wide pre-existing warning); add once the app ships a Pashto Cupertino fallback.
  for (final lang in ['en', 'fa']) {
    testWidgets('screens render without overflow ($lang)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 dp, a small phone
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app(const GentleMovementHubPage(), lang));
      await tester.pumpAndSettle();
      expect(find.byType(ListView), findsOneWidget);

      await tester.pumpWidget(_app(const GentleMovementSafetyPage(), lang));
      await tester.pumpAndSettle();

      final move = gentleMoves.firstWhere((m) => m.key == 'shoulder_rolls');
      await tester.pumpWidget(_app(GentleMovementSessionPage(move: move, level: SafetyLevel.clear), lang));
      await tester.pumpAndSettle();

      // Intro -> player. No video plugin in tests, so clips fall back to the text card.
      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton).last);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Rest sheet, then end.
      await tester.tap(find.byType(TextButton).last);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(BottomSheet), findsOneWidget);
      await tester.pumpWidget(const SizedBox()); // dispose timers
    });
  }

  testWidgets('rapid Next under 10 s closes only the session and logs nothing', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final move = gentleMoves.firstWhere((m) => m.key == 'shoulder_rolls');
    // No ActivityProvider above: any attempt to save a log would throw and fail the test.
    await tester.pumpWidget(_app(
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => GentleMovementSessionPage(move: move, level: SafetyLevel.clear),
            )),
            child: const Text('host'),
          ),
        ),
      ),
      'en',
    ));
    await tester.tap(find.text('host'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -4000));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton).last); // Start
    await tester.pump(const Duration(milliseconds: 500));

    final next = find.byIcon(Icons.arrow_forward_rounded);
    for (var i = 0; i < 5; i++) {
      if (next.evaluate().isEmpty) break;
      await tester.tap(next, warnIfMissed: false); // extra taps hit the last step twice
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(find.text('host'), findsOneWidget); // host route survived
    expect(find.byType(GentleMovementSessionPage), findsNothing);
    expect(find.text('That was very short, so it was not saved.'), findsOneWidget);
  });
}
