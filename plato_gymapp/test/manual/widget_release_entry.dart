// QA-only AOT entry point. Never used by the app's normal lib/main.dart build.
import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plato_gymapp/main.dart' as app;
import 'package:plato_gymapp/core/di/injection.dart';
import 'package:plato_gymapp/core/database/app_database.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/core/database/enums.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/features/home_widgets/application/home_widget_coordinator.dart';
import 'package:plato_gymapp/features/home_widgets/application/widget_snapshot_reader.dart';
import 'package:plato_gymapp/features/home_widgets/data/home_widget_gateway.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot.dart';
import 'package:plato_gymapp/features/auth/domain/repositories/auth_repository.dart';
import 'package:plato_gymapp/features/workout/data/repositories/workout_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final package = await HomeWidgetBridge.channel.invokeMethod<String>(
    'getPackageName',
  );
  if (package != 'vn.zenithas.plato.widgetrelease') {
    throw StateError('QA fixtures require the isolated .widgetrelease package');
  }
  final prefs = await SharedPreferences.getInstance();
  final done = prefs.getBool('widget_qa_bench_done') == true;
  if (!done) {
    final raw = prefs.getString('USER_PROFILE');
    if (raw != null && (jsonDecode(raw) as Map)['id'] != null) {
      throw StateError('Refusing to change an authenticated QA profile');
    }
    final db = await $FloorAppDatabase
        .databaseBuilder('plato_app_database.db')
        .build();
    try {
      final existing = await db.workoutDao.getAllHistory();
      if (existing.any((row) => !row.id.startsWith('widget-qa-'))) {
        throw StateError('Refusing to replace non-fixture history');
      }
      await db.workoutDao.deleteAllHistory();
      await db.workoutDao.insertSessions(_sessions(12, consecutiveWeeks: true));
    } finally {
      await db.close();
    }
    await prefs.setString(
      'USER_PROFILE',
      jsonEncode({
        'name': 'Widget verification',
        'current_rank_id': 5,
        'target_macros': <String, Object>{},
        'body_metrics': <String, Object>{},
      }),
    );
    await prefs.setString('app_lang', 'vi');
    await prefs.setBool('isFirstRun', false);
    await prefs.setBool('hasAskedPrePermission', true);
    await prefs.setBool('isBackgroundWorkoutEnabled', false);
    for (final key in [
      'tour_workout',
      'tour_log_workout',
      'tour_calendar',
      'tour_nutrition',
      'tour_timer_play_btn',
      'tour_exercise_library',
    ]) {
      await prefs.setBool(key, true);
    }
  }
  app.main();
  if (!done || const bool.fromEnvironment('PLATO_WIDGET_QA_BENCH_REPEAT'))
    unawaited(
      _verify(prefs).catchError((Object error, StackTrace stack) {
        debugPrint('WIDGET_RELEASE_FAILURE:$error\n$stack');
      }),
    );
}

Future<void> _wait(String label, FutureOr<bool> Function() condition) async {
  final deadline = DateTime.now().add(const Duration(minutes: 3));
  while (DateTime.now().isBefore(deadline)) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('Timed out: $label');
}

Future<int?> _count() async {
  final value = await HomeWidget.getWidgetData<String>(
    WidgetSnapshot.storageKey,
  );
  return value == null
      ? null
      : (jsonDecode(value) as Map)['weeklyStreak'] as int?;
}

Future<void> _verify(SharedPreferences prefs) async {
  // Benchmark interactive use after normal initialization, not a race with boot.
  await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
  await _wait(
    'app initialization',
    () =>
        HomeWidgetCoordinator.instance != null &&
        getIt.isRegistered<AppDatabase>(),
  );
  // Let the ordinary app initialization complete before requesting launcher consent.
  await Future<void>.delayed(const Duration(seconds: 3));
  for (final provider in HomeWidgetGateway.providers) {
    Future<bool> installed() async =>
        (await HomeWidget.getInstalledWidgets()).any(
          (widget) =>
              widget.androidClassName == provider ||
              widget.androidClassName ==
                  provider.substring('vn.zenithas.plato'.length),
        );
    if (!await installed()) {
      await _wait(
        'foreground pin request',
        () =>
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
      );
      debugPrint('WIDGET_RELEASE_PIN:${provider.split('.').last}');
      await HomeWidget.requestPinWidget(qualifiedAndroidName: provider);
      await _wait('launcher pin', installed);
    }
  }
  await _wait(
    'foreground benchmark',
    () => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
  );
  final db = getIt<AppDatabase>();
  final coordinator = HomeWidgetCoordinator.instance!;
  await prefs.reload();
  final profile = jsonDecode(prefs.getString('USER_PROFILE') ?? '{}') as Map;
  if (profile['id'] != null ||
      (await db.workoutDao.getAllHistory()).any(
        (row) => !row.id.startsWith('widget-qa-'),
      )) {
    throw StateError('Refusing to benchmark non-fixture or authenticated data');
  }
  final reader = WidgetSnapshotReader(
    auth: getIt<AuthRepository>(),
    workouts: getIt<WorkoutRepository>(),
    prefs: prefs,
  );
  final benchmarks = <Map<String, int>>[];
  final rounds = const bool.fromEnvironment('PLATO_WIDGET_QA_BENCH_REPEAT')
      ? 3
      : 1;
  for (var round = 0; round < rounds; round++) {
    for (final count in [0, 100, 10000]) {
      await db.workoutDao.deleteAllHistory();
      await coordinator.refreshNow();
      await _wait('cleared cache', () async => await _count() == 0);
      if (count > 0) await db.workoutDao.insertSessions(_sessions(count));
      final watch = Stopwatch()..start();
      await _wait(
        'committed history $count',
        () async => await _count() == (count == 0 ? 0 : 1),
      );
      final publishMs = watch.elapsedMilliseconds;
      final readWatch = Stopwatch()..start();
      final snapshot = await reader.read();
      final readMs = readWatch.elapsedMilliseconds;
      if (snapshot.weeklyStreak != (count == 0 ? 0 : 1)) {
        throw StateError('Probe did not read the committed fixture');
      }
      final nativeWatch = Stopwatch()..start();
      await HomeWidgetGateway().publish(snapshot);
      benchmarks.add({
        'round': round + 1,
        'sessions': count,
        'publishAfterCommitMs': publishMs,
        'readAndBuildMs': readMs,
        'nativePublishMs': nativeWatch.elapsedMilliseconds,
      });
      // The direct probe is outside the production coordinator. Drain both
      // publishers before changing fixtures, so an old probe cannot race the next round.
      final drainStarted = DateTime.now().microsecondsSinceEpoch;
      await coordinator.refreshNow();
      await _wait('probe drained $count', () async {
        final raw = await HomeWidget.getWidgetData<String>(
          WidgetSnapshot.storageKey,
        );
        if (raw == null) return false;
        final cached = jsonDecode(raw) as Map;
        return cached['weeklyStreak'] == (count == 0 ? 0 : 1) &&
            (cached['revision'] as num? ?? 0) >= drainStarted;
      });
    }
  }
  await db.workoutDao.deleteAllHistory();
  await db.workoutDao.insertSessions(_sessions(12, consecutiveWeeks: true));
  await _wait('final fixture', () async => await _count() == 12);
  await prefs.setBool('widget_qa_bench_done', true);
  debugPrint(
    'WIDGET_RELEASE_RESULTS:${jsonEncode({'benchmarks': benchmarks, 'finalStreak': await _count()})}',
  );
}

List<WorkoutSessionEntity> _sessions(
  int count, {
  bool consecutiveWeeks = false,
}) {
  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
  return List.generate(count, (index) {
    final at = DateTime(
      monday.year,
      monday.month,
      monday.day - (consecutiveWeeks ? index * 7 : 0),
    );
    final payload = WorkoutSessionPayload(
      exercises: [
        WorkoutExercise(
          id: 'qa-exercise',
          exercise: Exercise(
            id: 'qa-exercise',
            name: 'Widget verification',
            type: ExerciseType.REPS_ONLY,
            isDeleted: false,
          ),
          sets: [const ExerciseSet(id: 'qa-set', reps: 5, isCompleted: true)],
        ),
      ],
    );
    return WorkoutSessionEntity(
      id: 'widget-qa-$index',
      name: 'Widget verification',
      startTime: at.millisecondsSinceEpoch,
      endTime: at.add(const Duration(hours: 1)).millisecondsSinceEpoch,
      durationSeconds: 60,
      totalCaloriesBurned: 0,
      totalVolume: 0,
      totalSets: 1,
      xpEarned: 0,
      prCount: 0,
      isDeleted: false,
      payloadJson: jsonEncode(payload.toJson()),
      syncStatus: 'SYNCED',
      updatedAt: now.millisecondsSinceEpoch,
    );
  });
}
