import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/core/database/enums.dart';
import 'package:plato_gymapp/features/auth/data/models/user_models.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot_builder.dart';
import 'package:plato_gymapp/features/nutrition/data/models/nutrition_models.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/features/workout/domain/streak_calculator.dart';

const profile = UserProfile(
  activeRankId: 5,
  targetMacros: Macros(),
  detailedBodyMetrics: BodyMetrics(),
);
final monday = DateTime(2026, 12, 7, 12);

WorkoutSession workout(
  DateTime at, {
  ExerciseType type = ExerciseType.REPS_ONLY,
  ExerciseSet set = const ExerciseSet(id: 'set', reps: 5, isCompleted: true),
}) => WorkoutSession(
  id: 'w-${at.millisecondsSinceEpoch}',
  name: 'Workout',
  startTime: at.millisecondsSinceEpoch,
  endTime: at.add(const Duration(hours: 1)).millisecondsSinceEpoch,
  updatedAt: at.millisecondsSinceEpoch,
  sessionPayload: WorkoutSessionPayload(
    exercises: [
      WorkoutExercise(
        id: 'e',
        exercise: Exercise(
          id: 'e',
          name: 'Exercise',
          type: type,
          isDeleted: false,
        ),
        sets: [set],
      ),
    ],
  ),
);

WidgetSnapshot build(
  List<WorkoutSession> history, {
  DateTime? now,
  UserProfile? savedProfile = profile,
  bool setup = true,
}) => const WidgetSnapshotBuilder().build(
  history: history,
  profile: savedProfile,
  setupComplete: setup,
  scope: 'test-scope',
  generation: 4,
  now: now ?? monday,
  locale: 'vi',
);

WidgetSnapshot decode(
  Map<String, Object?> json, {
  DateTime? now,
  String scope = 'test-scope',
  int generation = 4,
  String locale = 'vi',
}) => WidgetSnapshot.decodeForDisplay(
  jsonEncode(json),
  scope: scope,
  generation: generation,
  now: now ?? monday,
  locale: locale,
);

void main() {
  test(
    'setup and unavailable profile remain unknown, not a fake zero or rank',
    () {
      final setup = build([], setup: false);
      expect(setup.state, WidgetSnapshotState.setupRequired);
      expect(setup.weeklyStreak, isNull);
      expect(setup.activeRankId, isNull);
      expect(setup.lit, isFalse);
      expect(
        build([], savedProfile: null).state,
        WidgetSnapshotState.unavailable,
      );
    },
  );

  test(
    'empty history is a real zero; rank comes from saved profile, not audit',
    () {
      final result = build([]);
      expect(result.state, WidgetSnapshotState.noHistory);
      expect(result.weeklyStreak, 0);
      expect(result.activeRankId, 5);
      expect(result.streakTier, 0);
      expect(profile.activeRankId, 5);
    },
  );

  test(
    'Monday retains previous streak without lighting this week, then expires',
    () {
      final history = [
        workout(DateTime(2026, 11, 30, 12)),
        workout(DateTime(2026, 11, 23, 12)),
      ];
      final current = build(history);
      expect(current.weeklyStreak, 2);
      expect(current.workedOutThisWeek, isFalse);
      expect(current.state, WidgetSnapshotState.pending);
      expect(current.lit, isFalse);
      expect(build(history, now: DateTime(2026, 12, 14)).weeklyStreak, 0);
      expect(
        build(history, now: DateTime(2026, 12, 14)).state,
        WidgetSnapshotState.pending,
      );
    },
  );

  test(
    'duplicate workouts in one week count once; deleting last one unlights',
    () {
      final previous = workout(DateTime(2026, 11, 30, 12));
      final a = workout(monday.subtract(const Duration(hours: 2)));
      final b = workout(monday.subtract(const Duration(hours: 1)));
      expect(build([previous, a, b]).weeklyStreak, 2);
      expect(build([previous, a.copyWith(isDeleted: true), b]).lit, isTrue);
      final removed = build([
        previous,
        a.copyWith(isDeleted: true),
        b.copyWith(isDeleted: true),
      ]);
      expect(removed.weeklyStreak, 1);
      expect(removed.workedOutThisWeek, isFalse);
    },
  );

  test('unfinished, future and invalid sets cannot start a streak', () {
    final good = workout(monday.subtract(const Duration(hours: 2)));
    final result = build([
      good.copyWith(endTime: null),
      good.copyWith(isDeleted: true),
      workout(monday.add(const Duration(days: 7))),
      workout(
        monday,
        set: const ExerciseSet(id: 's', reps: 0, isCompleted: true),
      ),
      workout(monday, set: const ExerciseSet(id: 's', reps: 5)),
    ]);
    expect(result.weeklyStreak, 0);
    expect(result.state, WidgetSnapshotState.noHistory);
  });

  for (final entry in [
    (
      ExerciseType.WEIGHT_REPS,
      const ExerciseSet(id: 's', reps: 1, isCompleted: true),
    ),
    (
      ExerciseType.REPS_ONLY,
      const ExerciseSet(id: 's', reps: 1, isCompleted: true),
    ),
    (
      ExerciseType.TIME_ONLY,
      const ExerciseSet(id: 's', durationTimeSeconds: 1, isCompleted: true),
    ),
    (
      ExerciseType.CARDIO_DISTANCE,
      const ExerciseSet(id: 's', distanceInKm: .1, isCompleted: true),
    ),
    (
      ExerciseType.CARDIO_STEPS,
      const ExerciseSet(id: 's', steps: 1, isCompleted: true),
    ),
  ]) {
    test('qualification matches app for ${entry.$1.name}', () {
      final session = workout(monday, type: entry.$1, set: entry.$2);
      expect(build([session]).weeklyStreak, 1);
      expect(build([session]).lit, isTrue);
      final wrong = workout(
        monday,
        type: entry.$1,
        set: const ExerciseSet(id: 's', weight: 100, isCompleted: true),
      );
      expect(build([wrong]).weeklyStreak, 0);
    });
  }

  for (final count in [1, 12, 49, 50, 99, 100, 1000]) {
    test('$count calendar weeks match app and correct fire boundary', () {
      final history = List.generate(
        count,
        (i) => workout(
          DateTime(monday.year, monday.month, monday.day - 7 * i, 11),
        ),
      );
      final result = build(history);
      expect(result.weeklyStreak, count);
      expect(result.weeklyStreak, StreakCalculator.count(history, monday));
      expect(
        result.streakTier,
        count < 50
            ? 1
            : count < 100
            ? 2
            : 3,
      );
      expect(result.activeRankId, 5);
      expect(result.localWeekStart, '2026-12-07');
    });
  }

  test('Sunday/Monday and year crossing use calendar dates', () {
    final sunday = DateTime(2027, 1, 3, 23, 59);
    final history = [
      workout(DateTime(2026, 12, 28, 12)),
      workout(DateTime(2026, 12, 21, 12)),
    ];
    expect(build(history, now: sunday).lit, isTrue);
    final after = build(history, now: DateTime(2027, 1, 4));
    expect(after.weeklyStreak, 2);
    expect(after.lit, isFalse);
    expect(after.localWeekStart, '2027-01-04');
    expect(build(history, now: sunday.toUtc()).localWeekStart, '2026-12-28');
  });

  test('wire round trip includes no profile, workout or identity payload', () {
    final result = build([workout(monday)]);
    final decoded = decode(result.toJson());
    expect(decoded.toJson(), result.toJson());
    expect(result.toJson().keys, isNot(contains('profile')));
    expect(result.toJson().keys, isNot(contains('history')));
  });

  test('foreign scope, old generation, changed locale or week hides cache', () {
    final value = build([workout(monday)]).toJson();
    expect(decode(value, scope: 'other').hasData, isFalse);
    expect(decode(value, generation: 5).hasData, isFalse);
    expect(decode(value, locale: 'en').hasData, isFalse);
    expect(decode(value, now: DateTime(2026, 12, 14)).hasData, isFalse);
    expect(decode({...value, 'utcOffsetMinutes': 999}).hasData, isFalse);
    expect(
      decode({
        ...value,
        'generatedAt': monday
            .add(const Duration(minutes: 1))
            .millisecondsSinceEpoch,
      }).hasData,
      isFalse,
    );
  });

  test(
    'truncated/unsupported/inconsistent caches do not crash or invent values',
    () {
      expect(
        WidgetSnapshot.decodeForDisplay(
          '{',
          scope: 'test-scope',
          generation: 4,
          now: monday,
          locale: 'vi',
        ).hasData,
        isFalse,
      );
      final value = build([workout(monday)]).toJson();
      for (final bad in [
        {...value, 'version': 2},
        {...value, 'version': 1.0},
        {...value, 'validUntil': 1},
        {...value, 'validUntil': null},
        {...value, 'weeklyStreak': -1},
        {...value, 'weeklyStreak': '12'},
        {...value, 'streakTier': 3},
        {...value, 'activeRankId': 99},
        {...value, 'workedOutThisWeek': false},
        {...value, 'state': 'unknown'},
        {...value, 'state': 'unavailable'},
        {...value, 'state': 'noHistory'},
        {...value, 'generation': null},
      ]) {
        expect(decode(bad).hasData, isFalse, reason: bad.toString());
      }
    },
  );
}
