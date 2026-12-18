import 'dart:convert';

import '../../workout/domain/streak_calculator.dart';

enum WidgetSnapshotState {
  setupRequired,
  noHistory,
  pending,
  active,
  unavailable,
}

/// Versioned local display data. It never contains workouts, names or credentials.
class WidgetSnapshot {
  static const version = 1;
  static const storageKey = 'plato_widget_snapshot_v1';

  final String scope;
  final int generation;
  final DateTime generatedAt;
  final String localWeekStart;
  final int utcOffsetMinutes;
  final String locale;
  final WidgetSnapshotState state;
  final int? weeklyStreak;
  final bool workedOutThisWeek;
  final int? activeRankId;

  const WidgetSnapshot({
    required this.scope,
    required this.generation,
    required this.generatedAt,
    required this.localWeekStart,
    required this.utcOffsetMinutes,
    required this.locale,
    required this.state,
    required this.weeklyStreak,
    required this.workedOutThisWeek,
    required this.activeRankId,
  });

  bool get hasData => weeklyStreak != null;
  int get validUntil {
    final week = DateTime.parse(localWeekStart);
    return DateTime(week.year, week.month, week.day + 7).millisecondsSinceEpoch;
  }

  int get streakTier => switch (weeklyStreak ?? 0) {
    <= 0 => 0,
    < 50 => 1,
    < 100 => 2,
    _ => 3,
  };
  bool get lit => hasData && workedOutThisWeek && weeklyStreak! > 0;

  static String weekKey(DateTime now) => StreakCalculator.weekStart(
    now.toLocal(),
  ).toIso8601String().split('T').first;

  factory WidgetSnapshot.neutral({
    required String scope,
    required int generation,
    required DateTime now,
    required String locale,
    WidgetSnapshotState state = WidgetSnapshotState.unavailable,
  }) => WidgetSnapshot(
    scope: scope,
    generation: generation,
    generatedAt: now,
    localWeekStart: weekKey(now),
    utcOffsetMinutes: now.toLocal().timeZoneOffset.inMinutes,
    locale: locale,
    state: state,
    weeklyStreak: null,
    workedOutThisWeek: false,
    activeRankId: null,
  );

  bool isCurrentFor({
    required String scope,
    required int generation,
    required DateTime now,
    required String locale,
  }) =>
      this.scope == scope &&
      this.generation == generation &&
      this.locale == locale &&
      !generatedAt.isAfter(now) &&
      localWeekStart == weekKey(now) &&
      utcOffsetMinutes == now.toLocal().timeZoneOffset.inMinutes;

  Map<String, Object?> toJson() => {
    'version': version,
    'scope': scope,
    'generation': generation,
    'generatedAt': generatedAt.millisecondsSinceEpoch,
    'validUntil': validUntil,
    'localWeekStart': localWeekStart,
    'utcOffsetMinutes': utcOffsetMinutes,
    'locale': locale,
    'state': state.name,
    'weeklyStreak': weeklyStreak,
    'workedOutThisWeek': workedOutThisWeek,
    'streakTier': streakTier,
    'activeRankId': activeRankId,
  };

  /// Invalid, foreign-scope or old-week cache is unknown, never a fabricated zero.
  static WidgetSnapshot decodeForDisplay(
    String? encoded, {
    required String scope,
    required int generation,
    required DateTime now,
    required String locale,
  }) {
    final neutral = WidgetSnapshot.neutral(
      scope: scope,
      generation: generation,
      now: now,
      locale: locale,
    );
    try {
      final json = jsonDecode(encoded ?? '') as Map<String, dynamic>;
      if (json['version'] is! int ||
          json['version'] != version ||
          json['scope'] is! String ||
          (json['scope'] as String).isEmpty ||
          json['generation'] is! int ||
          (json['generation'] as int) < 0 ||
          json['generatedAt'] is! int ||
          json['validUntil'] is! int ||
          json['localWeekStart'] is! String ||
          json['utcOffsetMinutes'] is! int ||
          !const ['en', 'vi'].contains(json['locale']) ||
          json['workedOutThisWeek'] is! bool)
        return neutral;
      final state = WidgetSnapshotState.values.byName(json['state'] as String);
      final count = json['weeklyStreak'] as int?;
      final rank = json['activeRankId'] as int?;
      final known =
          state == WidgetSnapshotState.active ||
          state == WidgetSnapshotState.pending ||
          state == WidgetSnapshotState.noHistory;
      if (known) {
        if (count == null ||
            count < 0 ||
            rank == null ||
            rank < 1 ||
            rank > 8 ||
            (state == WidgetSnapshotState.active) !=
                json['workedOutThisWeek'] ||
            (state == WidgetSnapshotState.active && count == 0) ||
            (state == WidgetSnapshotState.noHistory && count != 0))
          return neutral;
      } else if (count != null ||
          rank != null ||
          json['workedOutThisWeek'] != false) {
        return neutral;
      }
      final result = WidgetSnapshot(
        scope: json['scope'] as String,
        generation: json['generation'] as int,
        generatedAt: DateTime.fromMillisecondsSinceEpoch(
          json['generatedAt'] as int,
        ),
        localWeekStart: json['localWeekStart'] as String,
        utcOffsetMinutes: json['utcOffsetMinutes'] as int,
        locale: json['locale'] as String,
        state: state,
        weeklyStreak: count,
        workedOutThisWeek: json['workedOutThisWeek'] as bool,
        activeRankId: rank,
      );
      return json['streakTier'] is int &&
              json['streakTier'] == result.streakTier &&
              json['validUntil'] == result.validUntil &&
              result.isCurrentFor(
                scope: scope,
                generation: generation,
                now: now,
                locale: locale,
              )
          ? result
          : neutral;
    } on FormatException {
      return neutral;
    } on TypeError {
      return neutral;
    } on ArgumentError {
      return neutral;
    }
  }
}
