import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:wellmate/core/providers/syncProvider.dart';
import 'package:wellmate/core/seed/defaultActivities.dart';
import 'package:wellmate/features/dailyActivities/domain/entities/activity.dart';
import 'package:wellmate/features/dailyActivities/domain/entities/activityLog.dart';
import 'package:wellmate/features/dailyActivities/domain/repositories/activityRepository.dart';
import 'package:wellmate/features/dailyActivities/domain/useCases/addActivity.dart';
import 'package:wellmate/features/dailyActivities/domain/useCases/addActivityLog.dart';
import 'package:wellmate/features/dailyActivities/domain/useCases/getActivity.dart';
import 'package:wellmate/features/dailyActivities/domain/useCases/getTodayHydrationGlasses.dart';
import 'package:wellmate/features/dailyActivities/domain/useCases/updateActivity.dart';
import 'package:wellmate/features/dailyActivities/presentation/pages/dailyActivities.dart';
import 'package:wellmate/features/dailyActivities/presentation/providers/activityProvider.dart';
import 'package:wellmate/l10n/app_localizations.dart';

/// Both morning activities done, 3 glasses of water so far.
class _Repo extends Fake implements ActivityRepository {
  @override
  Future<List<Activity>> getActivities() async => [
        for (final a in defaultActivities)
          Activity(
            id: a.id,
            title: a.title,
            isActive: !{'morning_intentions', 'activity_mood_calibration'}.contains(a.title),
            duration: a.duration,
            iconPath: a.iconPath,
            route: a.route,
          ),
      ];

  @override
  Future<int> getTodayHydrationGlasses() async => 3;

  @override
  Future<void> addActivity(Activity activity) async {}

  @override
  Future<void> updateActivity(Activity activity) async {}

  @override
  Future<void> addActivityLog(ActivityLog log) async {}
}

class _Sync extends Fake implements SyncProvider {}

void main() {
  // Pashto skipped for the same reason as gentle_movement_screens_test (no Cupertino 'ps').
  for (final lang in ['en', 'fa']) {
    testWidgets('daily activities renders without overflow ($lang)', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340); // 360 x 780 dp
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      final repo = _Repo();
      final provider = ActivityProvider(
        addActivity: AddActivity(repo),
        getActivities: GetActivities(repo),
        updateActivity: UpdateActivity(repo),
        addActivityLog: AddActivityLog(repo),
        getTodayHydrationGlasses: GetTodayHydrationGlasses(repo),
        syncProvider: _Sync(),
      );

      await tester.pumpWidget(ProviderScope(
        child: ChangeNotifierProvider<ActivityProvider>.value(
          value: provider,
          child: MaterialApp(
            locale: Locale(lang),
            supportedLocales: const [Locale('en'), Locale('fa'), Locale('ps')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const DailyActivitiesPage(),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      final loc = await AppLocalizations.delegate.load(Locale(lang));
      expect(find.byType(FilledButton), findsOneWidget); // "Right now" hero
      expect(find.text(loc.daAllDoneSection(2)), findsOneWidget); // morning folded

      await tester.tap(find.text(loc.daAllDoneSection(2)));
      await tester.pumpAndSettle();
      expect(find.text(loc.daAllDoneSection(2)), findsNothing);
      expect(find.text(loc.daDoneToday), findsNWidgets(2));

      // Filter to Care: only hydration remains, showing glasses.
      await tester.ensureVisible(find.text(loc.daCatCare)); // chip row scrolls sideways on small phones
      await tester.pumpAndSettle();
      await tester.tap(find.text(loc.daCatCare));
      await tester.pumpAndSettle();
      expect(find.text(loc.daGlasses(3)), findsOneWidget);
      expect(find.text(loc.daDoneToday), findsNothing);
    });
  }
}
