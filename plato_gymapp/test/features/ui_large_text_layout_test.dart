import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:responsive_framework/responsive_framework.dart';
import 'package:showcaseview/showcaseview.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:plato_gymapp/core/bloc/tour/tour_cubit.dart';
import 'package:plato_gymapp/core/di/injection.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/core/database/enums.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_dialog.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_countdown_text.dart';
import 'package:plato_gymapp/core/designsystem/theme/app_theme.dart';
import 'package:plato_gymapp/features/auth/data/models/user_models.dart';
import 'package:plato_gymapp/features/auth/domain/repositories/auth_repository.dart';
import 'package:plato_gymapp/core/navigation/main_scaffold.dart';
import 'package:plato_gymapp/features/nutrition/presentation/bloc/nutrition_cubit.dart';
import 'package:plato_gymapp/features/nutrition/presentation/screens/nutrition_screen.dart';
import 'package:plato_gymapp/features/profile/presentation/bloc/stats_cubit.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/profile_screen.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/workout_history_screen.dart';
import 'package:plato_gymapp/features/gamification/data/models/gamification_models.dart';
import 'package:plato_gymapp/features/gamification/presentation/bloc/gamification_cubit.dart';
import 'package:plato_gymapp/features/gamification/presentation/screens/gamification_screen.dart';
import 'package:plato_gymapp/features/gamification/presentation/screens/rank_screen.dart';
import 'package:plato_gymapp/features/gamification/presentation/bloc/rank_cubit.dart';
import 'package:plato_gymapp/features/gamification/domain/rank_calculator.dart';
import 'package:plato_gymapp/features/workout/presentation/screens/workout_screen.dart';
import 'package:plato_gymapp/features/auth/presentation/screens/onboarding_screen.dart';
import 'package:plato_gymapp/features/nutrition/data/models/nutrition_models.dart';
import 'package:plato_gymapp/features/profile/presentation/bloc/profile_cubit.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/stats/history_detail_screen.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/stats/heatmap_detail_screen.dart';
import 'package:plato_gymapp/features/workout/presentation/screens/exercise_details_screen.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/stats/hexagon_detail_screen.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/stats/load_analysis_detail_screen.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/features/workout/presentation/bloc/active_session_cubit.dart';
import 'package:plato_gymapp/features/workout/presentation/bloc/workout_cubit.dart';
import 'package:plato_gymapp/features/workout/presentation/bloc/exercise_library_cubit.dart';
import 'package:plato_gymapp/features/workout/presentation/components/workout_shared_ui.dart';
import 'package:plato_gymapp/features/workout/presentation/screens/exercise_library_screen.dart';
import 'package:plato_gymapp/i18n/strings.g.dart';

class _Profile extends Cubit<ProfileState> implements ProfileCubit {
  _Profile([UserProfile? userProfile])
    : super(
        ProfileState(
          userProfile:
              userProfile ??
              const UserProfile(
                targetMacros: Macros(
                  calories: 2000,
                  protein: 150,
                  carbs: 200,
                  fat: 60,
                ),
                detailedBodyMetrics: BodyMetrics(),
              ),
        ),
      );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Workout extends Cubit<WorkoutState> implements WorkoutCubit {
  _Workout([List<WorkoutSession> history = const []])
    : super(WorkoutState(historicalWorkoutSessionsList: history));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Library extends Cubit<ExerciseLibraryState>
    implements ExerciseLibraryCubit {
  _Library(super.initialState);
  void show(ExerciseLibraryState state) => emit(state);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Active extends Cubit<ActiveSessionState> implements ActiveSessionCubit {
  @override
  final SharedPreferences prefs;
  _Active(this.prefs) : super(const ActiveSessionState());
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AuthRepo implements AuthRepository {
  @override
  String? get currentUserId => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Nutrition extends Cubit<NutritionState> implements NutritionCubit {
  _Nutrition() : super(const NutritionState());
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Stats extends Cubit<StatsState> implements StatsCubit {
  _Stats([List<WorkoutSession> history = const []])
    : super(StatsState(workouts: history, isLoading: false));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Gamification extends Cubit<GamificationState>
    implements GamificationCubit {
  _Gamification()
    : super(
        const GamificationState(
          stats: UserGamificationStats(),
          leaderboard: [],
        ),
      );
  @override
  Future<void> loadLeaderboard({bool forceRefresh = false}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Rank extends Cubit<RankScreenState?> implements RankCubit {
  _Rank(super.initialState);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _exercise = Exercise(
  id: 'exercise',
  name: 'A long custom exercise name',
  type: ExerciseType.WEIGHT_REPS,
  isDeleted: false,
  isCustom: true,
  primaryMuscle: MuscleGroup.MIDDLE_CHEST,
  secondaryMuscles: const [MuscleGroup.TRICEPS],
);

List<WorkoutSession> _chartHistory() => [
  for (var i = 0; i < 3; i++)
    WorkoutSession(
      id: 'history-$i',
      updatedAt: DateTime.now().millisecondsSinceEpoch,
      name: 'Workout with a long name for layout verification',
      startTime: DateTime.now()
          .subtract(Duration(days: i + 1))
          .millisecondsSinceEpoch,
      endTime: DateTime.now()
          .subtract(Duration(days: i + 1))
          .add(const Duration(hours: 1))
          .millisecondsSinceEpoch,
      sessionPayload: WorkoutSessionPayload(
        exercises: [
          WorkoutExercise(
            id: 'history-exercise-$i',
            exercise: _exercise,
            sets: [
              ExerciseSet(
                id: 'history-set-$i',
                reps: 10,
                weight: 50,
                isCompleted: true,
              ),
            ],
          ),
        ],
      ),
    ),
];

void main() {
  late SharedPreferences prefs;
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('en');
    await initializeDateFormatting('vi');
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({'tour_exercise_library': true});
    prefs = await SharedPreferences.getInstance();
    getIt.registerSingleton<SharedPreferences>(prefs);
    getIt.registerSingleton<AuthRepository>(_AuthRepo());
  });
  tearDown(() async {
    await getIt.reset();
  });

  Future<void> host(
    WidgetTester tester,
    Widget screen, {
    double scale = 2,
    AppLocale locale = AppLocale.vi,
    Size size = const Size(320, 640),
    _Library? library,
    bool reduceMotion = true,
    List<WorkoutSession> history = const [],
    RankScreenState? rankState,
    ThemeData? appTheme,
    UserProfile? userProfile,
  }) async {
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = (details) {
      debugPrint(details.toString());
      previousErrorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousErrorHandler);
    LocaleSettings.setLocale(locale);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final profile = _Profile(userProfile);
    final nutrition = _Nutrition();
    final stats = _Stats(history);
    final gamification = _Gamification();
    final active = _Active(prefs);
    addTearDown(nutrition.close);
    addTearDown(stats.close);
    addTearDown(gamification.close);
    addTearDown(active.close);
    final workout = _Workout(history);
    final rank = _Rank(rankState);
    addTearDown(rank.close);
    final tour = TourCubit(prefs);
    final lib =
        library ??
        _Library(
          const ExerciseLibraryState(
            loadStatus: ExerciseLibraryLoadStatus.ready,
          ),
        );
    addTearDown(profile.close);
    addTearDown(workout.close);
    addTearDown(tour.close);
    addTearDown(lib.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: MultiBlocProvider(
          providers: [
            BlocProvider<ProfileCubit>.value(value: profile),
            BlocProvider<NutritionCubit>.value(value: nutrition),
            BlocProvider<StatsCubit>.value(value: stats),
            BlocProvider<GamificationCubit>.value(value: gamification),
            BlocProvider<ActiveSessionCubit>.value(value: active),
            BlocProvider<WorkoutCubit>.value(value: workout),
            BlocProvider<RankCubit>.value(value: rank),
            BlocProvider<TourCubit>.value(value: tour),
            BlocProvider<ExerciseLibraryCubit>.value(value: lib),
          ],
          child: MaterialApp(
            theme: appTheme ?? AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reduceMotion,
              ),
              child: ResponsiveBreakpoints.builder(
                breakpoints: const [
                  Breakpoint(start: 0, end: 450, name: MOBILE),
                  Breakpoint(start: 451, end: 800, name: TABLET),
                  Breakpoint(start: 801, end: double.infinity, name: DESKTOP),
                ],
                child: child!,
              ),
            ),
            // ignore: deprecated_member_use
            home: ShowCaseWidget(builder: (context) => screen),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('library states fit 320px at text scale $scale', (
      tester,
    ) async {
      final lib = _Library(const ExerciseLibraryState());
      await host(
        tester,
        const ExerciseLibraryScreen(),
        scale: scale,
        library: lib,
      );
      expect(tester.takeException(), isNull);
      lib.show(
        const ExerciseLibraryState(loadStatus: ExerciseLibraryLoadStatus.error),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.common.error_generic), findsOneWidget);
      expect(tester.takeException(), isNull);
      lib.show(
        const ExerciseLibraryState(loadStatus: ExerciseLibraryLoadStatus.ready),
      );
      await tester.pumpAndSettle();
      expect(find.text(t.common.none), findsOneWidget);
      expect(tester.takeException(), isNull);
      lib.show(
        ExerciseLibraryState(
          exercises: [_exercise],
          loadStatus: ExerciseLibraryLoadStatus.ready,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final nameRow = tester.getRect(
        find.byKey(const ValueKey('exercise-library-name-row')),
      );
      final name = tester.getRect(
        find.byKey(const ValueKey('exercise-library-name')),
      );
      final customBadge = tester.getRect(
        find.byKey(const ValueKey('exercise-library-custom-badge')),
      );
      expect(name.left, closeTo(nameRow.left, .5));
      expect(customBadge.right, closeTo(nameRow.right, .5));
      expect(name.center.dy, closeTo(customBadge.center.dy, .5));
      lib.show(
        ExerciseLibraryState(
          exercises: [_exercise],
          loadStatus: ExerciseLibraryLoadStatus.error,
        ),
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(find.text(t.common.error_generic), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField).first, 'no-such-exercise');
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text(t.explore.msg_library_not_found), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final size in [
    const Size(320, 480),
    const Size(390, 844),
    const Size(768, 640),
  ]) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('rank journey/countdown and history fit $size at $scale', (
        tester,
      ) async {
        final now = DateTime.now();
        await host(
          tester,
          const RankScreen(),
          size: size,
          scale: scale,
          reduceMotion: scale != 1,
          locale: scale == 2 ? AppLocale.en : AppLocale.vi,
          appTheme: scale == 2 ? AppTheme.darkTheme : AppTheme.lightTheme,
          rankState: RankScreenState(
            currentRankId: 3,
            totalRp: 250,
            cycleStartTimeMillis: now
                .subtract(const Duration(days: 5))
                .millisecondsSinceEpoch,
            history: [
              for (var i = 0; i < 3; i++)
                RankTimelineItem(
                  rankId: i + 1,
                  achievedAtMillis: now
                      .subtract(Duration(days: 30 * (3 - i)))
                      .millisecondsSinceEpoch,
                  unlockReasonDescription: 'rank.zone_maintain',
                ),
            ],
          ),
        );
        await tester.pump(const Duration(milliseconds: 900));
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(t.rank.tab_history));
        await tester.pumpAndSettle();
        expect(find.text(t.rank.title_history_chart), findsOneWidget);
        final historyBounds = tester.getRect(
          find.byKey(const ValueKey('rank-history-content')),
        );
        final titleBounds = tester.getRect(
          find.byKey(const ValueKey('rank-history-title')),
        );
        final filterBounds = tester.getRect(
          find.byKey(const ValueKey('rank-history-filter')),
        );
        expect(titleBounds.left, closeTo(historyBounds.left, .5));
        expect(filterBounds.right, closeTo(historyBounds.right, .5));
        expect(titleBounds.center.dy, closeTo(filterBounds.center.dy, .5));
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.text(t.stats.lbl_time_range_all));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.stats.lbl_time_range_all));
        await tester.pumpAndSettle();
        expect(find.text(t.rank.msg_all_time_chart), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byType(Scrollable).hitTestable().last,
          const Offset(0, -500),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets(
    'rank loading, empty history, expired countdown and info fit large text',
    (tester) async {
      await host(
        tester,
        const RankScreen(),
        scale: 3,
        size: const Size(320, 480),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await host(
        tester,
        const RankScreen(),
        scale: 3,
        size: const Size(320, 480),
        rankState: RankScreenState(
          currentRankId: 8,
          totalRp: 9999,
          cycleStartTimeMillis: DateTime.now()
              .subtract(Duration(days: RankConfig.rollingWindowDays + 1))
              .millisecondsSinceEpoch,
          history: const [],
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.rank.msg_season_ended), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(t.rank.tab_history));
      await tester.pumpAndSettle();
      expect(find.text(t.rank.msg_history_empty), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Symbols.info).first);
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(t.common.understood));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(t.common.understood));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final name in ['history', 'hexagon', 'load', 'heatmap', 'exercise']) {
      testWidgets('populated $name screen fits at scale $scale', (
        tester,
      ) async {
        final history = _chartHistory();
        final screen = switch (name) {
          'history' => HistoryDetailScreen(workouts: history, onBack: () {}),
          'hexagon' => HexagonDetailScreen(workouts: history, onBack: () {}),
          'load' => LoadAnalysisDetailScreen(workouts: history, onBack: () {}),
          'heatmap' => HeatmapDetailScreen(
            workouts: history,
            gender: Gender.MALE,
            onBack: () {},
          ),
          _ => ExerciseDetailsScreen(exercise: _exercise),
        };
        await host(tester, screen, scale: scale, history: history);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        if (name == 'history') {
          final header = tester.getRect(
            find.byKey(const ValueKey('stats-history-filter-header')),
          );
          final label = tester.getRect(
            find.byKey(const ValueKey('stats-history-filter-label')),
          );
          final control = tester.getRect(
            find.byKey(const ValueKey('stats-history-filter-control')),
          );
          expect(label.left, closeTo(header.left, .5));
          expect(control.right, closeTo(header.right, .5));
          expect(label.center.dy, closeTo(control.center.dy, .5));
        }
        if (name == 'exercise') {
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('exercise-muscle-tags')),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is SingleChildScrollView &&
                    w.scrollDirection == Axis.horizontal,
              ),
            ),
            findsOneWidget,
          );
          for (final label in [
            t.explore.tab_ex_dtl_progress,
            t.rank.tab_history,
          ]) {
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
            if (label == t.explore.tab_ex_dtl_progress) {
              final header = tester.getRect(
                find.byKey(const ValueKey('exercise-progress-header')),
              );
              final title = tester.getRect(
                find.byKey(const ValueKey('exercise-progress-title')),
              );
              final range = tester.getRect(
                find.byKey(const ValueKey('exercise-progress-range')),
              );
              expect(title.left, closeTo(header.left + 24, .5));
              expect(range.right, closeTo(header.right - 24, .5));
              expect(title.center.dy, closeTo(range.center.dy, .5));
            }
            expect(tester.takeException(), isNull);
          }
        }
        if (find.byType(Scrollable).hitTestable().evaluate().isNotEmpty) {
          await tester.drag(
            find.byType(Scrollable).hitTestable().last,
            const Offset(0, -700),
          );
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        }
        if (find.byIcon(Symbols.info).evaluate().isNotEmpty) {
          await tester.tap(find.byIcon(Symbols.info).first);
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
          await tester.ensureVisible(find.text(t.common.understood));
          await tester.tap(find.text(t.common.understood));
          await tester.pump(const Duration(milliseconds: 500));
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final scale in [1.0, 2.0, 3.0]) {
    for (final width in [320.0, 390.0, 768.0]) {
      testWidgets('profile RP stays right at width $width scale $scale', (
        tester,
      ) async {
        await host(
          tester,
          const ProfileScreen(),
          scale: scale,
          size: Size(width, 844),
          userProfile: const UserProfile(
            displayName: 'hihihihihihihihihihihihihihihii',
            currentRp: 19,
            activeRankId: 2,
            targetMacros: Macros(
              calories: 2000,
              protein: 150,
              carbs: 200,
              fat: 60,
            ),
            detailedBodyMetrics: BodyMetrics(),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        final content = find.byKey(const ValueKey('profile-rank-content'));
        final bounds = tester.getRect(content);
        final points = tester.getRect(
          find.byKey(const ValueKey('profile-rank-points')),
        );
        final countdown = tester.getRect(
          find.descendant(of: content, matching: find.byType(GymCountdownText)),
        );
        final badge = tester.getRect(
          find.descendant(of: content, matching: find.byType(RankBadge)),
        );
        expect(badge.left, closeTo(bounds.left, .5));
        expect(points.right, closeTo(bounds.right, .5));
        expect(countdown.right, closeTo(bounds.right, .5));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
      testWidgets(
        'load columns retain both edges at width $width scale $scale',
        (tester) async {
          await host(
            tester,
            LoadAnalysisDetailScreen(workouts: _chartHistory(), onBack: () {}),
            scale: scale,
            size: Size(width, 844),
          );
          await tester.pump(const Duration(seconds: 1));
          final content = tester.getRect(
            find.byKey(const ValueKey('load-current-content')),
          );
          expect(
            tester
                .getRect(find.byKey(const ValueKey('load-current-zone')))
                .right,
            closeTo(content.right, .5),
          );
          expect(
            tester.getRect(find.text(t.stats.lbl_load_acute)).left,
            closeTo(content.left, .5),
          );
          expect(
            tester.getRect(find.text(t.stats.lbl_load_chronic)).right,
            closeTo(content.right, .5),
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  for (final tab in ['workout', 'nutrition', 'gamification', 'profile']) {
    for (final scale in [1.0, 2.0, 3.0]) {
      testWidgets('$tab main tab fits at scale $scale', (tester) async {
        final index = [
          'workout',
          'nutrition',
          'gamification',
          'profile',
        ].indexOf(tab);
        globalActiveTabIndex.value = index;
        addTearDown(() => globalActiveTabIndex.value = 0);
        final Widget screen = switch (tab) {
          'workout' => const WorkoutScreen(),
          'nutrition' => const NutritionScreen(),
          'gamification' => const GamificationScreen(),
          _ => const ProfileScreen(),
        };
        await host(tester, screen, scale: scale);
        expect(tester.takeException(), isNull);
        if (tab == 'nutrition') {
          final macros = find.byKey(const ValueKey('nutrition-macro-content'));
          expect(macros, findsNWidgets(3));
          for (final element in macros.evaluate()) {
            final content = find.byWidget(element.widget);
            final bounds = tester.getRect(content);
            final label = tester.getRect(
              find.descendant(
                of: content,
                matching: find.byKey(const ValueKey('nutrition-macro-label')),
              ),
            );
            final ratio = tester.getRect(
              find.descendant(
                of: content,
                matching: find.byKey(const ValueKey('nutrition-macro-ratio')),
              ),
            );
            expect(label.left, closeTo(bounds.left, .5));
            expect(ratio.right, closeTo(bounds.right, .5));
            expect(label.center.dy, closeTo(ratio.center.dy, .5));
          }
        }
        if (find.byType(Scrollable).evaluate().isNotEmpty) {
          await tester.drag(
            find.byType(Scrollable).first,
            const Offset(0, -400),
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final reduceMotion in [true, false]) {
    testWidgets(
      'onboarding fits large text and keyboard (reduced: $reduceMotion)',
      (tester) async {
        await host(
          tester,
          OnboardingScreen(onFinishOnboarding: () {}),
          scale: 3,
          reduceMotion: reduceMotion,
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(tester.takeException(), isNull);
        tester.view.viewInsets = const FakeViewPadding(bottom: 260);
        addTearDown(tester.view.resetViewInsets);
        await tester.showKeyboard(find.byType(TextField).first);
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final scale in [1.0, 2.0, 3.0]) {
    testWidgets('workout history groupings fit at scale $scale', (
      tester,
    ) async {
      await host(
        tester,
        const WorkoutHistoryScreen(),
        scale: scale,
        history: _chartHistory(),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      for (final grouping in WorkoutHistoryGrouping.values) {
        final selector = tester.widget<SegmentedButton<WorkoutHistoryGrouping>>(
          find.byType(SegmentedButton<WorkoutHistoryGrouping>),
        );
        selector.onSelectionChanged!({grouping});
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('onboarding form steps fit at scale $scale', (tester) async {
      Future<void> finishQuestion() async {
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(tester.takeException(), isNull);
      }

      Future<void> send(int step) async {
        final button = find
            .descendant(
              of: find.byKey(ValueKey(step)),
              matching: find.byIcon(Symbols.send),
            )
            .last;
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await finishQuestion();
      }

      await host(
        tester,
        OnboardingScreen(onFinishOnboarding: () {}),
        scale: scale,
      );
      await finishQuestion();
      await tester.enterText(find.byType(TextField).first, 'Plato');
      await send(0);
      await tester.enterText(find.byType(TextField).first, '28');
      await send(1);
      await tester.enterText(find.byType(TextField).at(0), '170');
      await tester.enterText(find.byType(TextField).at(1), '70');
      for (var i = 0; i < 4; i++) {
        final next = find.text(t.common.next).last;
        await tester.ensureVisible(next);
        await tester.pump();
        await tester.tap(next);
        await finishQuestion();
      }
      final done = find.text(t.common.done).last;
      await tester.ensureVisible(done);
      await tester.pump();
      await tester.tap(done);
      await finishQuestion();
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('library multi-select controls fit at scale $scale', (
      tester,
    ) async {
      final library = _Library(
        ExerciseLibraryState(
          exercises: [_exercise],
          loadStatus: ExerciseLibraryLoadStatus.ready,
        ),
      );
      await host(
        tester,
        const ExerciseLibraryScreen(mode: LibraryMode.multiSelect),
        library: library,
        scale: scale,
      );
      await tester.ensureVisible(find.text(_exercise.name));
      await tester.pump();
      final name = find.text(_exercise.name);
      final viewport = find
          .ancestor(of: name, matching: find.byType(Scrollable))
          .first;
      final visibleName = tester
          .getRect(name)
          .intersect(tester.getRect(viewport));
      expect(visibleName.isEmpty, isFalse);
      await tester.tapAt(visibleName.center);
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        find.text(t.explore.btn_library_add_selected_count(arg1: '1')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('complete-set hit target stays 48px with large text', (
    tester,
  ) async {
    final active = _Active(prefs);
    addTearDown(active.close);
    await host(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ActiveExerciseCard(
            workoutExercise: WorkoutExercise(
              id: 'one',
              exercise: _exercise,
              sets: const [ExerciseSet(id: 'set', weight: 10, reps: 10)],
            ),
            exerciseIndex: 0,
            activeSessionCubit: active,
            isReorderMode: false,
          ),
        ),
      ),
      scale: 3,
    );
    expect(tester.takeException(), isNull);
    final control = find.descendant(
      of: find.byKey(const ValueKey('complete-set-set')),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(control), const Size(48, 48));
    await tester.pumpWidget(const SizedBox());
  });

  for (final name in ['history', 'hexagon', 'load']) {
    testWidgets('$name statistics fit large text', (tester) async {
      final Widget screen = switch (name) {
        'history' => HistoryDetailScreen(workouts: const [], onBack: () {}),
        'hexagon' => HexagonDetailScreen(workouts: const [], onBack: () {}),
        _ => LoadAnalysisDetailScreen(workouts: const [], onBack: () {}),
      };
      await host(tester, screen, scale: 3);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final width in [390.0, 768.0]) {
    testWidgets('dialog actions preserve equal widths at $width', (
      tester,
    ) async {
      await host(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => GymDialog.showConfirm(
                context: context,
                title: t.common.title_delete_dialog_main,
                message: t.common.msg_delete_dialog_warn,
                confirmText: t.common.delete,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
        scale: 1,
        size: Size(width, 844),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final actions = tester.getRect(
        find.byKey(const ValueKey('standard-dialog-actions')),
      );
      final buttons = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(FilledButton),
      );
      expect(buttons, findsNWidgets(2));
      final cancel = tester.getRect(buttons.at(0));
      final confirm = tester.getRect(buttons.at(1));
      expect(cancel.width, closeTo(confirm.width, .5));
      expect(cancel.left, closeTo(actions.left + 4, .5));
      expect(confirm.right, closeTo(actions.right - 4, .5));
      expect(cancel.center.dy, closeTo(confirm.center.dy, .5));
      expect(confirm.left - cancel.right, closeTo(8, .5));
      expect(tester.takeException(), isNull);
      await tester.tap(buttons.at(0));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('confirmation dialog fits large text and a short viewport', (
    tester,
  ) async {
    await host(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => GymDialog.showConfirm(
              context: context,
              title: t.common.title_delete_dialog_main,
              message: t.common.msg_delete_dialog_warn,
            ),
            child: const Text('Open'),
          ),
        ),
      ),
      scale: 3,
      size: const Size(320, 480),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text(t.common.cancel));
    await tester.tap(find.text(t.common.cancel));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
