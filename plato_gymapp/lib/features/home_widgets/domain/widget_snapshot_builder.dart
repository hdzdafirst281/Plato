import '../../auth/data/models/user_models.dart';
import '../../gamification/domain/rank_calculator.dart';
import '../../workout/data/models/workout_models.dart';
import '../../workout/domain/streak_calculator.dart';
import 'widget_snapshot.dart';

class WidgetSnapshotBuilder {
  const WidgetSnapshotBuilder();

  WidgetSnapshot build({
    required List<WorkoutSession> history,
    required UserProfile? profile,
    required bool setupComplete,
    required String scope,
    required int generation,
    required DateTime now,
    required String locale,
  }) {
    if (scope.isEmpty ||
        generation < 0 ||
        !const ['en', 'vi'].contains(locale)) {
      throw ArgumentError('Invalid widget scope, generation or locale');
    }
    if (!setupComplete || profile == null) {
      return WidgetSnapshot.neutral(
        scope: scope,
        generation: generation,
        now: now,
        locale: locale,
        state: !setupComplete
            ? WidgetSnapshotState.setupRequired
            : WidgetSnapshotState.unavailable,
      );
    }
    final localNow = now.toLocal();
    final weeks = StreakCalculator.weeks(history, localNow);
    final count = StreakCalculator.count(history, localNow);
    final done = weeks.contains(StreakCalculator.weekStart(localNow));
    return WidgetSnapshot(
      scope: scope,
      generation: generation,
      generatedAt: now,
      localWeekStart: WidgetSnapshot.weekKey(localNow),
      utcOffsetMinutes: localNow.timeZoneOffset.inMinutes,
      locale: locale,
      state: done
          ? WidgetSnapshotState.active
          : weeks.isEmpty
          ? WidgetSnapshotState.noHistory
          : WidgetSnapshotState.pending,
      weeklyStreak: count,
      workedOutThisWeek: done,
      // Read the stored rank; use the same invalid-ID display fallback as the app.
      activeRankId: RankConfig.getRankById(profile.activeRankId).id,
    );
  }
}
