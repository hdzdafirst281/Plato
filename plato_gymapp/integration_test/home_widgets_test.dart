import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:plato_gymapp/main.dart' as app;
import 'package:plato_gymapp/core/di/injection.dart';
import 'package:plato_gymapp/core/database/app_database.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/core/navigation/app_router.dart';
import 'package:plato_gymapp/features/auth/domain/repositories/auth_repository.dart';
import 'package:plato_gymapp/features/home_widgets/application/home_widget_coordinator.dart';
import 'package:plato_gymapp/features/home_widgets/data/home_widget_gateway.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot.dart';
import 'package:plato_gymapp/features/home_widgets/presentation/home_widget_launch_host.dart';
import 'package:plato_gymapp/features/workout/data/repositories/workout_repository.dart';
import 'package:plato_gymapp/features/workout/presentation/bloc/active_session_cubit.dart';
import 'package:plato_gymapp/features/workout/presentation/screens/workout_screen.dart';
import 'package:plato_gymapp/i18n/strings.g.dart';
import '../test/features/home_widgets/widget_snapshot_test.dart' as f;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Production widget data, launch readiness, conflict, permission and invalidation',
    (tester) async {
      final package = await HomeWidgetBridge.channel.invokeMethod<String>(
        'getPackageName',
      );
      expect(
        package,
        'vn.zenithas.plato.widgetdev',
        reason: 'Never mutate a real user installation',
      );
      // The Android integration runner reinstalls this isolated package. Allow
      // the launcher harness to pin both production providers before app boot.
      final needsPins =
          (await HomeWidget.getInstalledWidgets())
              .where((w) => HomeWidgetGateway.isProvider(w.androidClassName))
              .length <
          2;
      // ignore: avoid_print -- machine-readable handshake with the launcher harness.
      print(
        needsPins ? 'WIDGET_TEST_WAITING_FOR_PINS' : 'WIDGET_TEST_PINS_READY',
      );
      final pinDeadline = DateTime.now().add(const Duration(minutes: 3));
      while ((await HomeWidget.getInstalledWidgets())
                  .where(
                    (w) => HomeWidgetGateway.isProvider(w.androidClassName),
                  )
                  .length <
              2 &&
          DateTime.now().isBefore(pinDeadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('isFirstRun', false);
      await prefs.setString('app_lang', 'vi');
      await prefs.setString('USER_PROFILE', jsonEncode(f.profile.toJson()));
      for (final key in [
        'tour_workout',
        'tour_log_workout',
        'tour_nutrition',
        'tour_calendar',
        'tour_timer_play_btn',
        'tour_exercise_library',
      ]) {
        await prefs.setBool(key, true);
      }
      await prefs.setBool('hasAskedPrePermission', true);
      await prefs.setBool('isBackgroundWorkoutEnabled', false);
      final nowDraft = DateTime.now();
      final draft = f
          .workout(nowDraft)
          .copyWith(
            id: 'widget-restored-draft',
            endTime: null,
            sessionPayload: f
                .workout(nowDraft)
                .sessionPayload
                .copyWith(exercises: []),
          );
      await prefs.setString(
        'DRAFT_WORKOUT_STATE',
        jsonEncode({
          'activeWorkout': draft.toJson(),
          'workoutStartTimeOffset': nowDraft.millisecondsSinceEpoch,
          'workoutTimerSeconds': 0,
        }),
      );
      final restoredId = draft.id;
      app.main();
      Future<void> until(
        String label,
        FutureOr<bool> Function() predicate,
      ) async {
        final deadline = DateTime.now().add(const Duration(seconds: 45));
        while (DateTime.now().isBefore(deadline)) {
          await tester.pump(const Duration(milliseconds: 100));
          if (await predicate()) return;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        fail('Timed out: $label');
      }

      Future<Map<String, dynamic>> snapshot() async =>
          jsonDecode(
                await HomeWidget.getWidgetData<String>(
                      WidgetSnapshot.storageKey,
                    ) ??
                    '{}',
              )
              as Map<String, dynamic>;
      await until(
        'main shell ready',
        () => find.byType(HomeWidgetLaunchHost).evaluate().isNotEmpty,
      );
      final active = tester
          .element(find.byType(HomeWidgetLaunchHost))
          .read<ActiveSessionCubit>();
      await active.draftReady;
      expect(active.state.activeWorkout?.id, restoredId);
      final widgets = await HomeWidget.getInstalledWidgets();
      expect(
        widgets
            .where((w) => HomeWidgetGateway.isProvider(w.androidClassName))
            .length,
        greaterThanOrEqualTo(2),
      );
      final results = <String, Object?>{
        'package': package,
        'draftRestoredBeforeLaunch':
            active.state.activeWorkout?.id == restoredId,
      };
      var sequence = 0;
      Future<void> launch(String action) async {
        HomeWidgetBridge.events.add(
          MethodCall('launch', {
            'action': action,
            'nonce': 'integration-${sequence++}',
            'scope': prefs.getString('home_widget_scope') ?? '',
            'generation': prefs.getInt('home_widget_generation') ?? 0,
          }),
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }

      Future<void> settleLaunch() async {
        // Native launches run between frames; keep rendering while their
        // navigation/permission futures settle before a separate user tap.
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
        await Future<void>.delayed(const Duration(milliseconds: 750));
      }

      if (active.state.activeWorkout == null) {
        await launch('startEmptyWorkout');
        await until(
          'empty workout starts',
          () => active.state.activeWorkout != null,
        );
      }
      final originalId = active.state.activeWorkout!.id;
      AppRouter.router.go('/profile');
      await tester.pump(const Duration(milliseconds: 200));
      await launch('openWorkout');
      await until(
        'body opens Workout',
        () =>
            AppRouter.router.routeInformationProvider.value.uri.path ==
                '/workout' &&
            !AppRouter.expandWorkoutScreenNotifier.value,
      );
      expect(active.state.activeWorkout!.id, originalId);
      results['bodyDoesNotCreateSession'] = true;
      await settleLaunch();
      final recoveryTitle = find.text(t.workout.title_recovery_status.trim());
      await until(
        'recovery heading ready',
        () => recoveryTitle.evaluate().isNotEmpty,
      );
      expect(
        tester.renderObject<RenderParagraph>(recoveryTitle).didExceedMaxLines,
        isFalse,
        reason:
            'The recovery heading must stay readable in the available Workout pane',
      );
      results['recoveryHeadingUnclipped'] = true;
      active.autoFinishedSessionNotifier.value = f
          .workout(DateTime.now())
          .copyWith(id: 'widget-auto-finished-notice');
      await until(
        'auto-finish result notice',
        () => find
            .text(t.workout.title_auto_finish_success)
            .evaluate()
            .isNotEmpty,
      );
      await tester.tap(find.text(t.common.confirm));
      await until(
        'auto-finish result notice dismissed',
        () => find.text(t.workout.title_auto_finish_success).evaluate().isEmpty,
      );
      await settleLaunch();
      expect(
        find.byType(WorkoutScreen),
        findsOneWidget,
        reason:
            'Dismissing a root dialog must preserve the nested Workout route',
      );
      results['autoFinishNoticePreservesWorkoutRoute'] = true;
      await launch('startEmptyWorkout');
      await until(
        'conflict dialog',
        () => find
            .text(t.workout.title_active_ssn_conflict)
            .evaluate()
            .isNotEmpty,
      );
      await launch('startEmptyWorkout');
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text(t.workout.title_active_ssn_conflict), findsOneWidget);
      await tester.tap(find.text(t.workout.btn_keep_ssn));
      await until(
        'keep dialog dismissed',
        () => find.text(t.workout.title_active_ssn_conflict).evaluate().isEmpty,
      );
      expect(active.state.activeWorkout!.id, originalId);
      results['keepPreservesDraft'] = true;
      await settleLaunch();
      await launch('startEmptyWorkout');
      await until(
        'replace conflict dialog',
        () => find
            .text(t.workout.title_active_ssn_conflict)
            .evaluate()
            .isNotEmpty,
      );
      await tester.tap(find.text(t.workout.btn_start_new_ssn));
      await until(
        'replacement confirmed',
        () =>
            active.state.activeWorkout?.id != originalId &&
            AppRouter.expandWorkoutScreenNotifier.value,
      );
      expect(active.state.activeWorkout!.exercises, isEmpty);
      results['replacementOnlyAfterConfirmation'] = true;
      active.cancelWorkout();
      await active.saveDraftToDisk();
      AppRouter.expandWorkoutScreenNotifier.value = false;
      await prefs.remove('hasAskedPrePermission');
      await settleLaunch();
      await launch('startEmptyWorkout');
      await until(
        'existing permission pre-dialog',
        () => find.text(t.workout.pre_permission_title).evaluate().isNotEmpty,
      );
      await launch('startEmptyWorkout');
      await tester.tap(find.text(t.workout.pre_permission_btn_later));
      await until(
        'foreground workout without permissions',
        () => active.state.activeWorkout != null,
      );
      expect(prefs.getBool('isBackgroundWorkoutEnabled'), isFalse);
      expect(active.state.activeWorkout!.exercises, isEmpty);
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text(t.workout.title_active_ssn_conflict), findsNothing);
      results['permissionLaterAndDoubleTapSafe'] = true;
      active.cancelWorkout();
      await active.saveDraftToDisk();
      AppRouter.expandWorkoutScreenNotifier.value = false;
      final db = getIt<AppDatabase>();
      final repo = getIt<WorkoutRepository>();
      final auth = getIt<AuthRepository>();
      await db.workoutDao.deleteAllHistory();
      await until(
        'real zero cache',
        () async => (await snapshot())['weeklyStreak'] == 0,
      );
      final now = DateTime.now();
      final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
      final session = f
          .workout(monday)
          .copyWith(
            id: 'widget-current-week',
            endTime: now.millisecondsSinceEpoch,
          );
      final stopwatch = Stopwatch()..start();
      await repo.saveFinishedWorkout(session);
      await until(
        'repository save updates widget without explicit refresh',
        () async {
          final data = await snapshot();
          return data['weeklyStreak'] == 1 && data['workedOutThisWeek'] == true;
        },
      );
      results['foregroundSaveToNativeMs'] = stopwatch.elapsedMilliseconds;
      await auth.saveProfile(auth.getProfile().copyWith(activeRankId: 8));
      await until(
        'saved rank updates without audit in widget',
        () async => (await snapshot())['activeRankId'] == 8,
      );
      results['savedRankUsed'] = true;
      await repo.deleteWorkout(session.id);
      await until('deleting last qualifying workout unlights widget', () async {
        final data = await snapshot();
        return data['weeklyStreak'] == 0 && data['workedOutThisWeek'] == false;
      });
      results['historyDeletionUpdatesBothStates'] = true;
      await prefs.setString('app_lang', 'en');
      LocaleSettings.setLocale(AppLocale.en);
      await until('locale propagates from the app', () async {
        final data = await snapshot();
        return data['locale'] == 'en' &&
            (data['labels'] as Map?)?['quick'] == 'Quick workout';
      });
      results['localeUpdates'] = true;
      final old = await snapshot();
      final coordinator = HomeWidgetCoordinator.instance!;
      await coordinator.beginAccountTransition(wipe: true);
      expect((await snapshot())['weeklyStreak'], isNull);
      await db.workoutDao.deleteAllHistory();
      await coordinator.completeLocalWipe();
      await coordinator.endAccountTransition();
      await until(
        'new local scope publishes',
        () async =>
            (await snapshot())['scope'] != old['scope'] &&
            (await snapshot())['weeklyStreak'] == 0,
      );
      final newScope = (await snapshot())['scope'];
      await HomeWidget.saveWidgetData<String>(
        HomeWidgetGateway.candidateKey,
        jsonEncode(old),
      );
      for (final provider in HomeWidgetGateway.providers) {
        await HomeWidget.updateWidget(qualifiedAndroidName: provider);
      }
      await tester.pump(const Duration(milliseconds: 400));
      expect((await snapshot())['scope'], newScope);
      results['oldScopeCannotOverwriteNewCache'] = true;
      final historyBenchmarks = <Map<String, Object>>[];
      final benchmarkWorkout = f.workout(monday);
      for (final count in [0, 100, 10000]) {
        await db.workoutDao.deleteAllHistory();
        await coordinator.refreshNow();
        await until(
          'history benchmark cleared $count',
          () async => (await snapshot())['weeklyStreak'] == 0,
        );
        final entities = List.generate(
          count,
          (index) => WorkoutSessionEntity(
            id: 'widget-benchmark-$index',
            name: 'Widget benchmark',
            startTime: benchmarkWorkout.startTime,
            endTime: benchmarkWorkout.endTime,
            durationSeconds: 60,
            totalCaloriesBurned: 0,
            totalVolume: 0,
            totalSets: 1,
            xpEarned: 0,
            prCount: 0,
            isDeleted: false,
            payloadJson: jsonEncode(benchmarkWorkout.sessionPayload.toJson()),
            syncStatus: 'SYNCED',
            updatedAt: now.millisecondsSinceEpoch,
          ),
        );
        if (entities.isNotEmpty) await db.workoutDao.insertSessions(entities);
        final afterCommit = Stopwatch()..start();
        await until(
          'history benchmark $count',
          () async =>
              (await snapshot())['weeklyStreak'] == (count == 0 ? 0 : 1),
        );
        historyBenchmarks.add({
          'sessions': count,
          'publishAfterCommitMs': afterCommit.elapsedMilliseconds,
          'processRssBytes': ProcessInfo.currentRss,
        });
      }
      results['historyBenchmarks'] = historyBenchmarks;
      await db.workoutDao.deleteAllHistory();
      // Leave a labelled, reproducible 12-week fixture for external launcher/headless checks.
      await prefs.setString('app_lang', 'vi');
      LocaleSettings.setLocale(AppLocale.vi);
      final entities = List.generate(12, (i) {
        final workout = f
            .workout(DateTime(monday.year, monday.month, monday.day - 7 * i))
            .copyWith(id: 'widget-fixture-$i');
        return WorkoutSessionEntity(
          id: workout.id,
          name: 'Widget verification',
          startTime: workout.startTime,
          endTime: workout.endTime,
          durationSeconds: 60,
          totalCaloriesBurned: 0,
          totalVolume: 0,
          totalSets: 1,
          xpEarned: 0,
          prCount: 0,
          isDeleted: false,
          payloadJson: jsonEncode(workout.sessionPayload.toJson()),
          syncStatus: 'SYNCED',
          updatedAt: now.millisecondsSinceEpoch,
        );
      });
      await db.workoutDao.insertSessions(entities);
      await until(
        'batch import updates real repository stream',
        () async => (await snapshot())['weeklyStreak'] == 12,
      );
      results['batchImportUpdates'] = true;
      final output = Directory(
        '${Directory(await getDatabasesPath()).parent.path}/files',
      );
      await File(
        '${output.path}/integration-widget-results.json',
      ).writeAsString(jsonEncode(results));
      binding.reportData = results;
      // ignore: avoid_print -- metrics/booleans only; no database or preferences export.
      print('WIDGET_RESULTS:${jsonEncode(results)}');
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
