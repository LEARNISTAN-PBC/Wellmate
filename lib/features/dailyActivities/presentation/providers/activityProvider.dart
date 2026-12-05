import 'dart:async'; // NEW (for unawaited)

import 'package:flutter/material.dart';
import 'package:wellmate/features/dailyActivities/domain/useCases/getTodayHydrationGlasses.dart';
import '../../../../core/providers/syncProvider.dart'; // NEW
import '../../../../core/seed/defaultActivities.dart';
import '../../domain/entities/activity.dart';
import '../../domain/entities/activityLog.dart';
import '../../domain/useCases/addActivity.dart';
import '../../domain/useCases/addActivityLog.dart';
import '../../domain/useCases/getActivity.dart';
import '../../domain/useCases/updateActivity.dart';

class ActivityProvider extends ChangeNotifier {
  final AddActivity addActivity;
  final GetActivities getActivities;
  final UpdateActivity updateActivity;
  final AddActivityLog addActivityLog;
  final GetTodayHydrationGlasses getTodayHydrationGlasses;
  final SyncProvider syncProvider; // NEW

  List<Activity> activities = [];

  ActivityProvider({
    required this.addActivity,
    required this.getActivities,
    required this.updateActivity,
    required this.addActivityLog,
    required this.getTodayHydrationGlasses,
    required this.syncProvider, // NEW
  });

  bool isLoading = false;
  int hydrationGlasses = 0;

  void _pushToCloud() {
    unawaited(syncProvider.refreshStatus());
    unawaited(syncProvider.sync());
  }

  Future<void> loadActivities() async {
    activities = await getActivities();
    notifyListeners();
  }

  Future<void> createActivity(Activity activity) async {
    await addActivity(activity);
    await loadActivities();
  }

  Future<void> toggleComplete(Activity activity) async {
    final updated = Activity(
      id: activity.id,
      title: activity.title,
      isActive: !activity.isActive,
      duration: activity.duration,
      iconPath: activity.iconPath,
      route: activity.route,
    );

    await updateActivity(updated);

    _pushToCloud();

    await loadActivities();
  }

  Future<void> seedIfEmpty() async {
    await loadActivities();

    // Add any default that is missing, so existing users also get new rows.
    final have = activities.map((a) => a.id).toSet();
    final missing = defaultActivities.where((a) => !have.contains(a.id)).toList();

    // Refresh changed defaults (e.g. duration). Only not-done rows: updateActivity
    // stamps completed_on = today for done rows, which would fake a completion.
    final stale = <Activity>[];
    for (final d in defaultActivities) {
      for (final a in activities) {
        if (a.id == d.id && a.isActive &&
            (a.title != d.title || a.duration != d.duration || a.iconPath != d.iconPath || a.route != d.route)) {
          stale.add(Activity(
            id: a.id,
            title: d.title,
            isActive: a.isActive,
            duration: d.duration,
            iconPath: d.iconPath,
            route: d.route,
          ));
        }
      }
    }
    if (missing.isEmpty && stale.isEmpty) return;

    for (final activity in missing) {
      await addActivity(activity);
    }
    for (final activity in stale) {
      await updateActivity(activity);
    }

    await loadActivities();
  }

  Future<void> saveActivityLog({
    required int activityId,
    required String value,
  }) async {
    isLoading = true;
    notifyListeners();

    final today = DateTime.now().toIso8601String().split('T').first;

    final log = ActivityLog(
      activityId: activityId,
      date: today,
      value: value,
    );

    await addActivityLog(log);

    _pushToCloud();

    await loadTodayHydrationGlasses();

    isLoading = false;
    notifyListeners();
  }

  /// Today's saved log value for [activityId], or null if none.
  Future<String?> getTodayLogValue(int activityId) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    // Reuses the repository the use case already holds (no new DI wiring).
    final logs = await addActivityLog.repository.getActivityLogs(activityId);
    for (final log in logs) {
      if (log.date == today) return log.value;
    }
    return null;
  }

  Future<void> loadTodayHydrationGlasses() async {
    hydrationGlasses = await getTodayHydrationGlasses();

    notifyListeners();
  }
}