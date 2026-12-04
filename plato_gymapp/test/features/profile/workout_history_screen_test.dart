import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:plato_gymapp/core/designsystem/theme/app_theme.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_marquee_text.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/core/database/enums.dart';
import 'package:plato_gymapp/features/auth/data/models/user_models.dart';
import 'package:plato_gymapp/features/nutrition/data/models/nutrition_models.dart';
import 'package:plato_gymapp/features/profile/presentation/bloc/profile_cubit.dart';
import 'package:plato_gymapp/features/profile/presentation/bloc/stats_cubit.dart';
import 'package:plato_gymapp/features/profile/presentation/screens/workout_history_screen.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/i18n/strings.g.dart';
import 'package:responsive_framework/responsive_framework.dart';

class _FakeStatsCubit extends Cubit<StatsState> implements StatsCubit {
  _FakeStatsCubit(List<WorkoutSession> workouts)
    : super(StatsState(workouts: workouts, isLoading: false));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeProfileCubit extends Cubit<ProfileState> implements ProfileCubit {
  _FakeProfileCubit()
    : super(
        const ProfileState(
          userProfile: UserProfile(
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

WorkoutSession _session({required String id, required DateTime date}) {
  return WorkoutSession(
    id: id,
    name: id,
    startTime: date.millisecondsSinceEpoch,
    updatedAt: date.millisecondsSinceEpoch,
    sessionPayload: const WorkoutSessionPayload(exercises: []),
  );
}

Future<void> _pumpFrames(WidgetTester tester, [int count = 8]) async {
  for (var frame = 0; frame < count; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _pumpHistory(
  WidgetTester tester, {
  bool reduceMotion = false,
  List<WorkoutSession>? workouts,
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  await initializeDateFormatting('en');
  await initializeDateFormatting('vi');
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final statsCubit = _FakeStatsCubit(
    workouts ??
        List.generate(
          12,
          (index) => _session(
            id: 'session-$index',
            date: DateTime(2026, 10, 31).subtract(Duration(days: index * 4)),
          ),
        ),
  );
  final profileCubit = _FakeProfileCubit();
  addTearDown(statsCubit.close);
  addTearDown(profileCubit.close);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const WorkoutHistoryScreen(),
      ),
      GoRoute(
        path: '/workout/workout_detail/:id',
        builder: (context, state) =>
            Scaffold(body: Text('details:${state.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    TranslationProvider(
      child: MultiBlocProvider(
        providers: [
          BlocProvider<StatsCubit>.value(value: statsCubit),
          BlocProvider<ProfileCubit>.value(value: profileCubit),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.darkTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
              textScaler: TextScaler.linear(textScale),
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
        ),
      ),
    ),
  );
  await _pumpFrames(tester, 60);
}

WorkoutHistoryGrouping _selectedGrouping(WidgetTester tester) => tester
    .widget<SegmentedButton<WorkoutHistoryGrouping>>(
      find.byType(SegmentedButton<WorkoutHistoryGrouping>),
    )
    .selected
    .single;

dynamic _morphLayer(WidgetTester tester) =>
    tester.widget(find.byKey(const ValueKey('workout-history-morph')));

// The summary scrolls independently; gestures target the history list below it.
Finder _historyScrollable() => find.byType(Scrollable).last;

Finder _historyCard(String id, {bool morph = false}) => find
    .descendant(
      of: morph
          ? find.byKey(const ValueKey('workout-history-morph'))
          : _historyScrollable(),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget.runtimeType.toString() == '_WorkoutHistoryCard' &&
            ((widget as dynamic).session as WorkoutSession).id == id,
      ),
    )
    .first;

List<({String text, Rect rect, double baseline, TextStyle style})> _labels(
  WidgetTester tester,
  Finder card,
) => find.descendant(of: card, matching: find.byType(Text)).evaluate().map((
  element,
) {
  final widget = element.widget as Text;
  final paragraph = element.findRenderObject()! as RenderParagraph;
  return (
    text: widget.data ?? widget.textSpan!.toPlainText(),
    rect: MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      Offset.zero & paragraph.size,
    ),
    baseline: paragraph
        .localToGlobal(
          Offset(
            0,
            paragraph.getDryBaseline(
                  paragraph.constraints,
                  TextBaseline.alphabetic,
                ) ??
                0,
          ),
        )
        .dy,
    style: DefaultTextStyle.of(element).style.merge(widget.style),
  );
}).toList();

void _expectLabelsMatch(
  List<({String text, Rect rect, double baseline, TextStyle style})> actual,
  List<({String text, Rect rect, double baseline, TextStyle style})> expected,
) {
  expect(
    actual.map((label) => label.text),
    expected.map((label) => label.text),
  );
  for (var index = 0; index < actual.length; index++) {
    final label = actual[index];
    final target = expected[index];
    expect(
      label.rect,
      rectMoreOrLessEquals(target.rect, epsilon: 0.1),
      reason: label.text,
    );
    expect(label.baseline, closeTo(target.baseline, 0.1), reason: label.text);
    expect(label.style.fontSize, closeTo(target.style.fontSize!, 0.001));
    expect(label.style.copyWith(fontSize: target.style.fontSize), target.style);
  }
}

void main() {
  test('history groups sessions by day, month, and year', () {
    final history = [
      _session(id: 'morning', date: DateTime(2025, 2, 10, 8)),
      _session(id: 'evening', date: DateTime(2025, 2, 10, 18)),
      _session(id: 'march', date: DateTime(2025, 3, 1)),
      _session(id: 'previous-year', date: DateTime(2024, 12, 20)),
    ];

    final days = groupWorkoutHistory(history, WorkoutHistoryGrouping.day);
    final months = groupWorkoutHistory(history, WorkoutHistoryGrouping.month);
    final years = groupWorkoutHistory(history, WorkoutHistoryGrouping.year);

    expect(days, hasLength(3));
    expect(days[DateTime(2025, 2, 10)], hasLength(2));
    expect(months, hasLength(3));
    expect(months[DateTime(2025, 2)], hasLength(2));
    expect(years, hasLength(2));
    expect(years[DateTime(2025)], hasLength(3));
  });

  test('history density increases with the time scale', () {
    expect(workoutHistoryColumnCount(WorkoutHistoryGrouping.day), 1);
    expect(workoutHistoryColumnCount(WorkoutHistoryGrouping.month), 3);
    expect(workoutHistoryColumnCount(WorkoutHistoryGrouping.year), 5);
  });

  test('history density adapts for tablet', () {
    expect(
      workoutHistoryColumnCount(WorkoutHistoryGrouping.day, isTablet: true),
      1,
    );
    expect(
      workoutHistoryColumnCount(WorkoutHistoryGrouping.month, isTablet: true),
      4,
    );
    expect(
      workoutHistoryColumnCount(WorkoutHistoryGrouping.year, isTablet: true),
      6,
    );
  });

  test('pinch zoom changes one grouping level and stops at the bounds', () {
    expect(
      workoutHistoryZoomTarget(WorkoutHistoryGrouping.year, zoomIn: true),
      WorkoutHistoryGrouping.month,
    );
    expect(
      workoutHistoryZoomTarget(WorkoutHistoryGrouping.month, zoomIn: true),
      WorkoutHistoryGrouping.day,
    );
    expect(
      workoutHistoryZoomTarget(WorkoutHistoryGrouping.day, zoomIn: false),
      WorkoutHistoryGrouping.month,
    );
    expect(
      workoutHistoryZoomTarget(WorkoutHistoryGrouping.month, zoomIn: false),
      WorkoutHistoryGrouping.year,
    );
    expect(
      workoutHistoryZoomTarget(WorkoutHistoryGrouping.day, zoomIn: true),
      isNull,
    );
    expect(
      workoutHistoryZoomTarget(WorkoutHistoryGrouping.year, zoomIn: false),
      isNull,
    );
  });

  test(
    'pinch level stays within one adjacent mode of its starting grouping',
    () {
      expect(workoutHistoryPinchLevel(WorkoutHistoryGrouping.day, 1), 0);
      expect(
        workoutHistoryPinchLevel(WorkoutHistoryGrouping.day, 0.5),
        closeTo(1, 1e-9),
      );
      expect(
        workoutHistoryPinchLevel(WorkoutHistoryGrouping.day, 0.25),
        closeTo(1, 1e-9),
      );
      expect(workoutHistoryPinchLevel(WorkoutHistoryGrouping.month, 2.0), 0);
      expect(
        workoutHistoryPinchLevel(WorkoutHistoryGrouping.year, 4.0),
        closeTo(1, 1e-9),
      );
      expect(workoutHistoryPinchLevel(WorkoutHistoryGrouping.day, 10), 0);
      expect(workoutHistoryPinchLevel(WorkoutHistoryGrouping.year, 0), 2);
      for (final level in [0.2, 0.8, 1.2, 1.8]) {
        expect(
          workoutHistoryPinchLevel(
            WorkoutHistoryGrouping.month,
            math.pow(2.0, 1 - level).toDouble(),
          ),
          closeTo(level, 1e-9),
        );
      }
    },
  );

  test('live widgets only replace the morph when it has fully settled', () {
    expect(workoutHistoryTargetReveal(0.92), 0);
    expect(workoutHistoryTargetReveal(0.96), 0);
    expect(workoutHistoryTargetReveal(1), 1);
    expect(workoutHistoryHeaderSlideProgress(0), 0);
    expect(workoutHistoryHeaderSlideProgress(0.5), closeTo(0.5, 0.0001));
    expect(workoutHistoryHeaderSlideProgress(1), 1);
  });

  test(
    'pinch gain is about thirty percent lower without a temporal filter',
    () {
      const scale = 0.8;
      final previous = -math.log(scale) / math.log(1.6);
      final current = workoutHistoryPinchLevel(
        WorkoutHistoryGrouping.day,
        scale,
      );
      expect(current / previous, closeTo(0.7, 0.03));
      expect(
        workoutHistoryPinchLevel(WorkoutHistoryGrouping.day, 0.79).round(),
        0,
      );
      expect(
        workoutHistoryPinchLevel(WorkoutHistoryGrouping.day, 0.70).round(),
        1,
      );
    },
  );

  for (final size in [const Size(390, 844), const Size(800, 1024)]) {
    for (final modes in [
      (WorkoutHistoryGrouping.day, WorkoutHistoryGrouping.month),
      (WorkoutHistoryGrouping.month, WorkoutHistoryGrouping.year),
      (WorkoutHistoryGrouping.year, WorkoutHistoryGrouping.month),
      (WorkoutHistoryGrouping.month, WorkoutHistoryGrouping.day),
    ]) {
      testWidgets(
        'card labels and marquee remain aligned at handoff $modes on $size',
        (tester) async {
          const title =
              'A very long workout title that keeps scrolling across the whole card';
          final session =
              _session(
                id: 'handoff',
                date: DateTime(2026, 11, 3, 13, 34),
              ).copyWith(
                name: title,
                prCount: 2,
                totalDurationSeconds: 3780,
                totalVolume: 302,
                totalSets: 3,
                sessionPayload: WorkoutSessionPayload(
                  exercises: [
                    WorkoutExercise(
                      id: 'exercise',
                      exercise: Exercise(
                        id: 'squat',
                        name: 'Squat with a long exercise preview',
                        type: ExerciseType.WEIGHT_REPS,
                        isDeleted: false,
                      ),
                    ),
                  ],
                ),
              );
          await _pumpHistory(
            tester,
            workouts: [session],
            size: size,
            textScale: 1.3,
          );
          final (source, target) = modes;
          String modeLabel(WorkoutHistoryGrouping mode) => switch (mode) {
            WorkoutHistoryGrouping.day => t.profile.history_group_day,
            WorkoutHistoryGrouping.month => t.calendar.view_month,
            WorkoutHistoryGrouping.year => t.calendar.view_year,
          };
          if (source != WorkoutHistoryGrouping.day) {
            await tester.tap(find.text(modeLabel(source)));
            await _pumpFrames(tester, 30);
          }
          await tester.pump(const Duration(seconds: 4));
          final marquee = tester.widget<GymMarqueeText>(
            find.descendant(
              of: _historyCard('handoff'),
              matching: find.byType(GymMarqueeText),
            ),
          );
          final animation = marquee.animation as AnimationController;
          final phase = animation.value;
          expect(phase, greaterThan(0.06));
          final center = tester.getCenter(_historyScrollable());
          final first = await tester.createGesture(pointer: 1);
          final second = await tester.createGesture(pointer: 2);
          await first.down(center - const Offset(60, 0));
          await second.down(center + const Offset(60, 0));
          await tester.pump(const Duration(milliseconds: 200));
          expect(animation.value, phase);
          expect(animation.isAnimating, isFalse);

          final direction = target.index - source.index;
          final offset = 60 * math.pow(2.0, -direction * 0.999999).toDouble();
          await first.moveTo(center - Offset(offset, 0));
          await second.moveTo(center + Offset(offset, 0));
          await _pumpFrames(tester, 16);
          expect(_selectedGrouping(tester), target);
          final dynamicCard = _historyCard('handoff', morph: true);
          final frozen = _labels(tester, dynamicCard);
          expect(
            frozen.length,
            greaterThanOrEqualTo(target == WorkoutHistoryGrouping.day ? 7 : 2),
          );
          _expectLabelsMatch(frozen, _labels(tester, _historyCard('handoff')));
          expect(animation.value, phase);

          await first.up();
          await second.up();
          for (
            var frame = 0;
            frame < 400 &&
                find
                    .byKey(const ValueKey('workout-history-morph'))
                    .evaluate()
                    .isNotEmpty;
            frame++
          ) {
            await tester.pump(const Duration(milliseconds: 1));
          }
          expect(
            find.byKey(const ValueKey('workout-history-morph')),
            findsNothing,
          );
          _expectLabelsMatch(_labels(tester, _historyCard('handoff')), frozen);
          expect(animation.isAnimating, isTrue);
          expect(animation.value, closeTo(phase, 0.001));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  test(
    'history card morph preserves both layouts and interpolates geometry',
    () {
      const from = Rect.fromLTWH(0, 100, 300, 160);
      const to = Rect.fromLTWH(208, 40, 92, 102);

      expect(workoutHistoryMorphRect(from, to, 0), from);
      expect(workoutHistoryMorphRect(from, to, 1), to);
      final halfway = workoutHistoryMorphRect(from, to, 0.5);
      final late = workoutHistoryMorphRect(from, to, 0.8);
      expect(halfway.width, greaterThan(to.width));
      expect(halfway.left, lessThan(late.left));
      expect(late.left, lessThan(to.left));
      expect(late.top, greaterThan(to.top));
      for (final progress in [0.1, 0.4, 0.8]) {
        expect(
          workoutHistoryMorphRect(to, from, 1 - progress),
          rectMoreOrLessEquals(workoutHistoryMorphRect(from, to, progress)),
        );
      }
      for (final progress in [0.1, 0.25, 0.4]) {
        final card = workoutHistoryMorphRect(
          const Rect.fromLTWH(0, 0, 300, 128),
          const Rect.fromLTWH(0, 0, 100, 154),
          progress,
        );
        expect(
          card.bottom,
          lessThan(140),
          reason: 'The next day header is still visible',
        );
      }
    },
  );

  testWidgets(
    'prepared pinch follows the next pointer frame in both directions',
    (tester) async {
      await _pumpHistory(tester);
      final center = tester.getCenter(_historyScrollable());
      final first = await tester.createGesture(pointer: 1);
      final second = await tester.createGesture(pointer: 2);
      await first.down(center - const Offset(60, 0));
      await second.down(center + const Offset(60, 0));
      for (final level in [0.2, 0.35, 0.22]) {
        final offset = 60 / math.pow(2, level);
        await first.moveTo(center - Offset(offset, 0));
        await second.moveTo(center + Offset(offset, 0));
        if (level == 0.2) {
          await _pumpFrames(tester);
        } else {
          await tester.pump();
        }
        expect(_morphLayer(tester).progress as double, closeTo(level, 1e-9));
      }
      await first.up();
      await second.up();
      await _pumpFrames(tester, 40);
      expect(_selectedGrouping(tester), WorkoutHistoryGrouping.day);
      expect(tester.takeException(), isNull);
    },
  );

  for (final frameTime in [
    const Duration(milliseconds: 16),
    const Duration(milliseconds: 250),
  ]) {
    for (final modes in [
      (WorkoutHistoryGrouping.day, WorkoutHistoryGrouping.month),
      (WorkoutHistoryGrouping.month, WorkoutHistoryGrouping.year),
      (WorkoutHistoryGrouping.year, WorkoutHistoryGrouping.month),
      (WorkoutHistoryGrouping.month, WorkoutHistoryGrouping.day),
    ]) {
      testWidgets(
        'whole grid follows slow and fast fingers without early plateaus $modes at $frameTime',
        (tester) async {
          await _pumpHistory(tester, textScale: 1.3);
          final (source, target) = modes;
          if (source != WorkoutHistoryGrouping.day) {
            await tester.tap(
              find.text(
                source == WorkoutHistoryGrouping.month
                    ? t.calendar.view_month
                    : t.calendar.view_year,
              ),
            );
            await _pumpFrames(tester, 30);
          }
          final center = tester.getCenter(_historyScrollable());
          final first = await tester.createGesture(pointer: 1);
          final second = await tester.createGesture(pointer: 2);
          await first.down(center - const Offset(60, 0));
          await second.down(center + const Offset(60, 0));
          final direction = target.index - source.index;
          final snapshots = <double, Map<String, Rect>>{};
          for (final progress in [
            0.02,
            0.15,
            0.3,
            0.48,
            0.5,
            0.6,
            0.8,
            0.98,
            0.8,
            0.6,
            0.48,
            0.3,
            0.15,
            0.02,
          ]) {
            final offset = 60 * math.pow(2, -direction * progress).toDouble();
            await first.moveTo(center - Offset(offset, 0));
            await second.moveTo(center + Offset(offset, 0));
            if (snapshots.isEmpty) {
              await _pumpFrames(tester);
            } else {
              await tester.pump(frameTime);
            }
            final morph = _morphLayer(tester);
            expect(morph.progress as double, closeTo(progress, 1e-9));
            final oldCards = (morph.from as dynamic).cards as Map;
            final newCards = (morph.to as dynamic).cards as Map;
            final sharedIds = oldCards.keys
                .where(newCards.containsKey)
                .cast<String>();
            expect(sharedIds.length, greaterThan(1));
            final current = <String, Rect>{};
            for (final id in sharedIds) {
              final oldRect = (oldCards[id] as dynamic).rect as Rect;
              final newRect = (newCards[id] as dynamic).rect as Rect;
              final rect = tester.getRect(_historyCard(id, morph: true));
              current[id] = rect;
              expect(
                (rect.width - oldRect.width) / (newRect.width - oldRect.width),
                closeTo(progress, 1e-6),
                reason: 'Every shared card must keep resizing: $id',
              );
              if (snapshots.containsKey(progress)) {
                expect(rect, rectMoreOrLessEquals(snapshots[progress]![id]!));
              }
            }
            final ids = {...oldCards.keys, ...newCards.keys};
            for (final id in ids) {
              final opacity = tester
                  .widget<Opacity>(
                    find
                        .descendant(
                          of: find.byKey(ValueKey('history-morph-card-$id')),
                          matching: find.byType(Opacity),
                        )
                        .first,
                  )
                  .opacity;
              if (oldCards.containsKey(id) && newCards.containsKey(id)) {
                expect(opacity, 1);
              } else {
                expect(opacity, greaterThan(0));
                expect(opacity, lessThan(1));
              }
            }
            snapshots[progress] = current;
            if (progress == 0.48) {
              await tester.pump(const Duration(milliseconds: 500));
              for (final id in sharedIds) {
                expect(
                  tester.getRect(_historyCard(id, morph: true)),
                  rectMoreOrLessEquals(current[id]!),
                );
              }
              expect(
                _morphLayer(tester).progress as double,
                closeTo(progress, 1e-9),
              );
            }
            if (progress != 0.5) {
              expect(
                _selectedGrouping(tester),
                progress < 0.5 ? source : target,
              );
            }
            expect(tester.takeException(), isNull);
          }
          await first.up();
          await second.up();
          await _pumpFrames(tester, 40);
          expect(_selectedGrouping(tester), source);
          expect(
            find.byKey(const ValueKey('workout-history-morph')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('release gives the remaining movement time to finish', (
    tester,
  ) async {
    await _pumpHistory(tester);
    final center = tester.getCenter(_historyScrollable());
    final first = await tester.createGesture(pointer: 1);
    final second = await tester.createGesture(pointer: 2);
    await first.down(center - const Offset(60, 0));
    await second.down(center + const Offset(60, 0));
    final offset = 60 / math.pow(2, 0.6);
    await first.moveTo(center - Offset(offset, 0));
    await second.moveTo(center + Offset(offset, 0));
    await _pumpFrames(tester);
    expect(_morphLayer(tester).progress as double, closeTo(0.6, 1e-9));
    await first.up();
    await second.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    // Release should ease out immediately instead of slowing down first.
    expect(_morphLayer(tester).progress as double, greaterThan(0.7));
    await tester.pump(const Duration(milliseconds: 192));
    final progress = _morphLayer(tester).progress as double;
    expect(progress, greaterThan(0.6));
    expect(progress, lessThan(1));
    await _pumpFrames(tester);
    expect(find.byKey(const ValueKey('workout-history-morph')), findsNothing);
    expect(_selectedGrouping(tester), WorkoutHistoryGrouping.month);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reaching a level with both fingers down preserves label and marquee phase',
    (tester) async {
      final session = _session(id: 'held', date: DateTime(2026, 11, 3, 13, 34))
          .copyWith(
            name:
                'A long session title for checking the paused marquee at year density',
          );
      await _pumpHistory(tester, workouts: [session]);
      await tester.tap(find.text(t.calendar.view_month));
      await _pumpFrames(tester, 30);
      await tester.pump(const Duration(seconds: 4));
      final animation =
          tester
                  .widget<GymMarqueeText>(
                    find.descendant(
                      of: _historyCard('held'),
                      matching: find.byType(GymMarqueeText),
                    ),
                  )
                  .animation
              as AnimationController;
      final phase = animation.value;
      final center = tester.getCenter(_historyScrollable());
      final first = await tester.createGesture(pointer: 1);
      final second = await tester.createGesture(pointer: 2);
      await first.down(center - const Offset(60, 0));
      await second.down(center + const Offset(60, 0));
      final offset = 60 / math.pow(2, 0.999999);
      await first.moveTo(center - Offset(offset, 0));
      await second.moveTo(center + Offset(offset, 0));
      await _pumpFrames(tester);
      final labels = _labels(tester, _historyCard('held', morph: true));
      await first.moveTo(center - const Offset(30, 0));
      await second.moveTo(center + const Offset(30, 0));
      await tester.pump();
      expect(_morphLayer(tester).progress as double, 1);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('workout-history-morph')),
          matching: find.byType(GymMarqueeText),
        ),
        findsNothing,
      );
      _expectLabelsMatch(_labels(tester, _historyCard('held')), labels);
      expect(animation.value, phase);
      expect(animation.isAnimating, isFalse);
      await first.up();
      await second.up();
      await tester.pump();
      _expectLabelsMatch(_labels(tester, _historyCard('held')), labels);
      expect(animation.isAnimating, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('pinch renders shared-card morph across month and year', (
    tester,
  ) async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('vi');
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final workouts = List.generate(
      12,
      (index) => _session(
        id: 'session-$index',
        date: DateTime(2026, 10, 31).subtract(Duration(days: index * 4)),
      ),
    );
    final statsCubit = _FakeStatsCubit(workouts);
    final profileCubit = _FakeProfileCubit();
    addTearDown(statsCubit.close);
    addTearDown(profileCubit.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MultiBlocProvider(
          providers: [
            BlocProvider<StatsCubit>.value(value: statsCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            builder: (context, child) => ResponsiveBreakpoints.builder(
              breakpoints: const [
                Breakpoint(start: 0, end: 450, name: MOBILE),
                Breakpoint(start: 451, end: 800, name: TABLET),
                Breakpoint(start: 801, end: double.infinity, name: DESKTOP),
              ],
              child: child!,
            ),
            home: const WorkoutHistoryScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));

    final listRect = tester.getRect(find.byType(ListView));
    final sourceVisibleIds = workouts.map((session) => session.id).where((id) {
      final finder = find.text(id);
      return finder.evaluate().isNotEmpty &&
          tester.getRect(finder.first).overlaps(listRect);
    }).toList();
    expect(sourceVisibleIds, hasLength(greaterThanOrEqualTo(2)));

    final center = tester.getCenter(find.byType(ListView));
    final firstFinger = await tester.createGesture(pointer: 1);
    final secondFinger = await tester.createGesture(pointer: 2);
    await firstFinger.down(center - const Offset(60, 0));
    await secondFinger.down(center + const Offset(60, 0));
    await tester.pump();
    final halfway = 60 / math.pow(2.0, 0.55);
    await firstFinger.moveTo(center - Offset(halfway, 0));
    await secondFinger.moveTo(center + Offset(halfway, 0));
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final interactiveMorph = find.byKey(
      const ValueKey('workout-history-morph'),
    );
    expect(interactiveMorph, findsOneWidget);
    final interactivePainter = tester.widget(interactiveMorph) as dynamic;
    expect(interactivePainter.progress as double, closeTo(0.5, 0.08));
    final sourceCards = (interactivePainter.from as dynamic).cards as Map;
    final targetCards = (interactivePainter.to as dynamic).cards as Map;
    expect(
      ((sourceCards['session-0'] as dynamic).session as WorkoutSession).id,
      'session-0',
    );
    expect(
      ((targetCards['session-0'] as dynamic).session as WorkoutSession).id,
      'session-0',
    );
    final targetPeriods = (interactivePainter.to as dynamic).periods as Map;
    expect(
      targetPeriods.values.any(
        (period) => (period as dynamic).subtitle != null,
      ),
      isTrue,
    );

    await firstFinger.moveTo(center - const Offset(30, 0));
    await secondFinger.moveTo(center + const Offset(30, 0));
    await tester.pump();
    final targetOpacities = tester
        .widgetList<Opacity>(
          find.ancestor(
            of: find.text('session-0'),
            matching: find.byType(Opacity),
          ),
        )
        .map((widget) => widget.opacity);
    expect(targetOpacities.any((opacity) => opacity == 1), isTrue);
    final headerFades = tester
        .widgetList<FadeTransition>(
          find.ancestor(
            of: find.text('31'),
            matching: find.byType(FadeTransition),
          ),
        )
        .map((widget) => widget.opacity.value);
    expect(headerFades.any((opacity) => opacity == 1), isTrue);

    var control = tester.widget<SegmentedButton<WorkoutHistoryGrouping>>(
      find.byType(SegmentedButton<WorkoutHistoryGrouping>),
    );
    expect(control.selected, {WorkoutHistoryGrouping.month});
    final gridRect = tester.getRect(find.byType(CustomScrollView));
    for (final id in sourceVisibleIds) {
      final finder = find.text(id);
      expect(finder, findsOneWidget);
      final rect = tester.getRect(finder);
      expect(
        rect.overlaps(gridRect),
        isTrue,
        reason: '$id should remain visible: card=$rect viewport=$gridRect',
      );
    }
    final monthVisibleIds = workouts.map((session) => session.id).where((id) {
      final finder = find.text(id);
      return finder.evaluate().isNotEmpty &&
          tester.getRect(finder.first).overlaps(gridRect);
    }).toList();

    // Continuing the same contact cannot skip from day through month to year.
    await firstFinger.moveTo(center - const Offset(15, 0));
    await secondFinger.moveTo(center + const Offset(15, 0));
    await tester.pump();
    expect(_selectedGrouping(tester), WorkoutHistoryGrouping.month);
    await firstFinger.up();
    await secondFinger.up();
    await tester.pump();

    await firstFinger.down(center - const Offset(60, 0));
    await secondFinger.down(center + const Offset(60, 0));
    await firstFinger.moveTo(center - const Offset(25, 0));
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await firstFinger.moveTo(center - const Offset(15, 0));
    await secondFinger.moveTo(center + const Offset(15, 0));
    await tester.pump();

    control = tester.widget<SegmentedButton<WorkoutHistoryGrouping>>(
      find.byType(SegmentedButton<WorkoutHistoryGrouping>),
    );
    expect(control.selected, {WorkoutHistoryGrouping.year});
    await firstFinger.up();
    await secondFinger.up();
    await tester.pump();
    final yearRect = tester.getRect(find.byType(CustomScrollView));
    for (final id in monthVisibleIds) {
      final finder = find.text(id);
      expect(finder, findsOneWidget);
      expect(
        tester.getRect(finder).overlaps(yearRect),
        isTrue,
        reason: '$id should remain visible in year mode',
      );
    }

    final yearCenter = tester.getCenter(find.byType(CustomScrollView));
    final fifthFinger = await tester.createGesture(pointer: 5);
    final sixthFinger = await tester.createGesture(pointer: 6);
    await fifthFinger.down(yearCenter - const Offset(60, 0));
    await sixthFinger.down(yearCenter + const Offset(60, 0));
    await tester.pump();
    await fifthFinger.moveTo(yearCenter - const Offset(75, 0));
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await fifthFinger.up();
    await sixthFinger.up();
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    control = tester.widget<SegmentedButton<WorkoutHistoryGrouping>>(
      find.byType(SegmentedButton<WorkoutHistoryGrouping>),
    );
    expect(control.selected, {WorkoutHistoryGrouping.year});
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'pinch keeps its original pair when reversed during layout preparation',
    (tester) async {
      await _pumpHistory(tester);
      await tester.tap(find.text(t.calendar.view_month));
      await _pumpFrames(tester, 30);
      final center = tester.getCenter(find.byType(CustomScrollView));
      final first = await tester.createGesture(pointer: 1);
      final second = await tester.createGesture(pointer: 2);
      await first.down(center - const Offset(60, 0));
      await second.down(center + const Offset(60, 0));
      await first.moveTo(center - const Offset(48, 0));
      await second.moveTo(center + const Offset(48, 0));
      await tester.pump();
      await first.moveTo(center - const Offset(69, 0));
      await second.moveTo(center + const Offset(69, 0));
      await _pumpFrames(tester);

      final painter = _morphLayer(tester);
      expect((painter.from as dynamic).grouping, WorkoutHistoryGrouping.month);
      expect((painter.to as dynamic).grouping, WorkoutHistoryGrouping.year);
      expect(painter.progress as double, 0);
      expect(_selectedGrouping(tester), WorkoutHistoryGrouping.month);

      await first.up();
      await second.up();
      await _pumpFrames(tester, 40);
      expect(_selectedGrouping(tester), WorkoutHistoryGrouping.month);
      expect(find.byKey(const ValueKey('workout-history-morph')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final reduceMotion in [false, true]) {
    for (final modes in [
      (WorkoutHistoryGrouping.day, WorkoutHistoryGrouping.month),
      (WorkoutHistoryGrouping.month, WorkoutHistoryGrouping.year),
      (WorkoutHistoryGrouping.year, WorkoutHistoryGrouping.month),
      (WorkoutHistoryGrouping.month, WorkoutHistoryGrouping.day),
    ]) {
      testWidgets(
        'one contact stays reversible within $modes (reduce motion: $reduceMotion)',
        (tester) async {
          await _pumpHistory(tester, reduceMotion: reduceMotion);
          final (source, target) = modes;
          if (source != WorkoutHistoryGrouping.day) {
            await tester.tap(
              find.text(
                source == WorkoutHistoryGrouping.month
                    ? t.calendar.view_month
                    : t.calendar.view_year,
              ),
            );
            await _pumpFrames(tester, 30);
          }
          final center = tester.getCenter(_historyScrollable());
          final first = await tester.createGesture(pointer: 1);
          final second = await tester.createGesture(pointer: 2);
          await first.down(center - const Offset(60, 0));
          await second.down(center + const Offset(60, 0));
          final direction = target.index - source.index;
          for (final progress in [2.0, 0.75, 0.2, -0.5, 1.8]) {
            final offset = 60 * math.pow(2, -direction * progress).toDouble();
            await first.moveTo(center - Offset(offset, 0));
            await second.moveTo(center + Offset(offset, 0));
            await _pumpFrames(tester);
            final morph = _morphLayer(tester);
            expect((morph.from as dynamic).grouping, source);
            expect((morph.to as dynamic).grouping, target);
            expect(
              _selectedGrouping(tester),
              progress >= 0.5 ? target : source,
            );
            expect(
              morph.progress as double,
              closeTo(
                reduceMotion
                    ? (progress >= 0.5 ? 1.0 : 0.0)
                    : progress.clamp(0.0, 1.0),
                1e-9,
              ),
            );
          }
          await first.up();
          await second.up();
          await _pumpFrames(tester, 40);
          expect(_selectedGrouping(tester), target);

          // Lifting resets the pair so a new contact can choose the other mode.
          final next = target == WorkoutHistoryGrouping.month
              ? (source == WorkoutHistoryGrouping.day
                    ? WorkoutHistoryGrouping.year
                    : WorkoutHistoryGrouping.day)
              : source;
          final nextDirection = next.index - target.index;
          await first.down(center - const Offset(60, 0));
          await second.down(center + const Offset(60, 0));
          final nextOffset = 60 * math.pow(2, -nextDirection).toDouble();
          await first.moveTo(center - Offset(nextOffset, 0));
          await second.moveTo(center + Offset(nextOffset, 0));
          await _pumpFrames(tester);
          await first.up();
          await second.up();
          await _pumpFrames(tester, 40);
          expect(_selectedGrouping(tester), next);
          expect(
            find.byKey(const ValueKey('workout-history-morph')),
            findsNothing,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  for (final reduceMotion in [false, true]) {
    testWidgets(
      'pinch selection follows the release threshold in both directions (reduce motion: $reduceMotion)',
      (tester) async {
        await _pumpHistory(tester, reduceMotion: reduceMotion);
        final center = tester.getCenter(find.byType(ListView));
        final first = await tester.createGesture(pointer: 1);
        final second = await tester.createGesture(pointer: 2);
        await first.down(center - const Offset(60, 0));
        await second.down(center + const Offset(60, 0));
        for (final level in [0.4, 0.6, 0.4]) {
          final offset = 60 / math.pow(2.0, level);
          await first.moveTo(center - Offset(offset, 0));
          await second.moveTo(center + Offset(offset, 0));
          await _pumpFrames(tester);
          expect(
            _selectedGrouping(tester),
            WorkoutHistoryGrouping.values[level.round()],
          );
          if (level > 0.5) {
            expect(
              find.text(t.profile.fmt_history_months(arg1: '2')),
              findsOneWidget,
            );
          } else {
            expect(
              find.text(t.profile.fmt_history_total(arg1: '12')),
              findsOneWidget,
            );
          }
        }
        await first.up();
        await second.up();
        await _pumpFrames(tester, 40);
        expect(_selectedGrouping(tester), WorkoutHistoryGrouping.day);
        expect(
          find.byKey(const ValueKey('workout-history-morph')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('session-0'));
        await _pumpFrames(tester, 30);
        expect(find.text('details:session-0'), findsOneWidget);
      },
    );

    testWidgets(
      'quick release preserves the selected level (reduce motion: $reduceMotion)',
      (tester) async {
        await _pumpHistory(tester, reduceMotion: reduceMotion);
        final center = tester.getCenter(find.byType(ListView));
        final first = await tester.createGesture(pointer: 1);
        final second = await tester.createGesture(pointer: 2);
        await first.down(center - const Offset(60, 0));
        await second.down(center + const Offset(60, 0));
        await first.moveTo(center - const Offset(15, 0));
        await second.moveTo(center + const Offset(15, 0));
        await tester.pump();
        expect(_selectedGrouping(tester), WorkoutHistoryGrouping.month);
        await first.up();
        await second.up();
        await _pumpFrames(tester, 40);
        expect(_selectedGrouping(tester), WorkoutHistoryGrouping.month);
        expect(
          find.byKey(const ValueKey('workout-history-morph')),
          findsNothing,
        );
        expect(
          find.text(t.profile.fmt_history_months(arg1: '2')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'pinch cannot enlarge day cards or shrink year cards past bounds',
    (tester) async {
      await _pumpHistory(tester);
      for (final grouping in [
        WorkoutHistoryGrouping.day,
        WorkoutHistoryGrouping.year,
      ]) {
        if (grouping == WorkoutHistoryGrouping.year) {
          await tester.tap(find.text(t.calendar.view_year));
          await _pumpFrames(tester, 30);
        }
        final card = find
            .ancestor(
              of: find.text('session-0'),
              matching: find.byType(InkWell),
            )
            .first;
        final before = tester.getRect(card);
        final center = tester.getCenter(_historyScrollable());
        final first = await tester.createGesture(pointer: 1);
        final second = await tester.createGesture(pointer: 2);
        await first.down(center - const Offset(60, 0));
        await second.down(center + const Offset(60, 0));
        final offset = grouping == WorkoutHistoryGrouping.day ? 120.0 : 10.0;
        await first.moveTo(center - Offset(offset, 0));
        await second.moveTo(center + Offset(offset, 0));
        await _pumpFrames(tester);
        expect(tester.getRect(card), before);
        expect(_selectedGrouping(tester), grouping);
        expect(
          find.byKey(const ValueKey('workout-history-morph')),
          findsNothing,
        );
        await first.up();
        await second.up();
        await _pumpFrames(tester, 20);
        expect(tester.getRect(card), before);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tablet day card renders the 2x2 metrics layout', (tester) async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('vi');
    tester.view.physicalSize = const Size(800, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final statsCubit = _FakeStatsCubit([
      _session(id: 'tablet-session', date: DateTime(2026, 11, 3, 18, 45)),
    ]);
    final profileCubit = _FakeProfileCubit();
    addTearDown(statsCubit.close);
    addTearDown(profileCubit.close);

    await tester.pumpWidget(
      TranslationProvider(
        child: MultiBlocProvider(
          providers: [
            BlocProvider<StatsCubit>.value(value: statsCubit),
            BlocProvider<ProfileCubit>.value(value: profileCubit),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            builder: (context, child) => ResponsiveBreakpoints.builder(
              breakpoints: const [
                Breakpoint(start: 0, end: 450, name: MOBILE),
                Breakpoint(start: 451, end: 800, name: TABLET),
                Breakpoint(start: 801, end: double.infinity, name: DESKTOP),
              ],
              child: child!,
            ),
            home: const WorkoutHistoryScreen(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('18:45'), findsOneWidget);
    expect(find.text('tablet-session'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'history mode switch preserves the session near the viewport center',
    () {
      final anchor = workoutHistoryAnchorIndex(
        scrollOffset: 350,
        maxScrollExtent: 800,
        viewportDimension: 200,
        itemCount: 10,
      );

      expect(anchor, 4);
      expect(
        workoutHistoryOffsetForAnchor(
          anchorIndex: anchor,
          maxScrollExtent: 800,
          viewportDimension: 200,
          itemCount: 10,
        ),
        350,
      );
    },
  );

  test('history anchor uses the leading visible session', () {
    expect(
      workoutHistoryLeadingSessionId({
        'offscreen': const Rect.fromLTWH(0, -80, 100, 40),
        'oct-31': const Rect.fromLTWH(0, 20, 100, 80),
        'oct-30': const Rect.fromLTWH(110, 20, 100, 80),
        'oct-28': const Rect.fromLTWH(0, 110, 100, 80),
      }, const Size(320, 500)),
      'oct-31',
    );
  });

  test('card header follows the selected grouping', () {
    final session = _session(id: 'header', date: DateTime(2026, 11, 3, 18, 45));

    expect(
      workoutHistoryCardHeader(session, WorkoutHistoryGrouping.day, 'vi'),
      '18:45',
    );
    expect(
      workoutHistoryCardHeader(session, WorkoutHistoryGrouping.month, 'vi'),
      '03',
    );
    expect(
      workoutHistoryCardHeader(session, WorkoutHistoryGrouping.year, 'vi'),
      '03/11',
    );
  });

  test(
    'resolveWorkoutSessionStartTime recovers start time when date is midnight',
    () {
      final directSession = _session(
        id: 'has-time',
        date: DateTime(2025, 2, 20, 17, 30),
      );
      expect(
        resolveWorkoutSessionStartTime(directSession),
        DateTime(2025, 2, 20, 17, 30),
      );
      expect(
        workoutSessionHasSpecificTime(
          resolveWorkoutSessionStartTime(directSession),
        ),
        isTrue,
      );

      // Midnight start time with endTime and durationSeconds
      final midnightWithEndTime = WorkoutSession(
        id: 'midnight-end',
        name: 'Session',
        startTime: DateTime(2025, 2, 20).millisecondsSinceEpoch,
        endTime: DateTime(2025, 2, 20, 18, 30).millisecondsSinceEpoch,
        totalDurationSeconds: 3600, // 1 hour -> start was 17:30
        updatedAt: DateTime(2025, 2, 20).millisecondsSinceEpoch,
        sessionPayload: const WorkoutSessionPayload(exercises: []),
      );
      expect(
        resolveWorkoutSessionStartTime(midnightWithEndTime),
        DateTime(2025, 2, 20, 17, 30),
      );

      // Midnight start time without endTime but updatedAt on same day
      final midnightWithUpdatedAt = WorkoutSession(
        id: 'midnight-updated',
        name: 'Session',
        startTime: DateTime(2025, 2, 20).millisecondsSinceEpoch,
        totalDurationSeconds: 1800, // 30 min -> start was 08:30
        updatedAt: DateTime(2025, 2, 20, 9, 0).millisecondsSinceEpoch,
        sessionPayload: const WorkoutSessionPayload(exercises: []),
      );
      expect(
        resolveWorkoutSessionStartTime(midnightWithUpdatedAt),
        DateTime(2025, 2, 20, 8, 30),
      );

      // Truly date-only session (no time on end or updated)
      final dateOnlySession = _session(
        id: 'date-only',
        date: DateTime(2025, 2, 20),
      );
      expect(
        workoutSessionHasSpecificTime(
          resolveWorkoutSessionStartTime(dateOnlySession),
        ),
        isFalse,
      );
    },
  );
}
