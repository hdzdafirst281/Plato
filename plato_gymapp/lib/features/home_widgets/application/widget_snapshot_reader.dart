import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/data/models/user_models.dart';
import '../../auth/domain/repositories/auth_repository.dart';
import '../../workout/data/repositories/workout_repository.dart';
import '../domain/widget_snapshot.dart';
import '../domain/widget_snapshot_builder.dart';

/// One local read; the foreground coordinator and background worker share this path.
class WidgetSnapshotReader {
  final AuthRepository auth;
  final WorkoutRepository workouts;
  final SharedPreferences prefs;
  final DateTime Function() clock;

  WidgetSnapshotReader({
    required this.auth,
    required this.workouts,
    required this.prefs,
    DateTime Function()? clock,
  }) : clock = clock ?? DateTime.now;

  ({String scope, int generation, String locale, bool ready, bool resetting})
  get _context {
    final user = auth.currentUserId?.trim();
    return (
      scope: user != null && user.isNotEmpty
          ? 'user_$user'
          : prefs.getString('home_widget_scope') ?? 'local',
      generation: prefs.getInt('home_widget_generation') ?? 0,
      locale: prefs.getString('app_lang') == 'vi' ? 'vi' : 'en',
      ready: prefs.getBool('isFirstRun') == false,
      resetting:
          prefs.getBool('home_widget_resetting') == true ||
          prefs.getBool('home_widget_reset_failed') == true,
    );
  }

  Future<WidgetSnapshot> read() async {
    await prefs.reload();
    final before = _context;
    WidgetSnapshot neutral(WidgetSnapshotState state) {
      final current = _context;
      return WidgetSnapshot.neutral(
        scope: current.scope,
        generation: current.generation,
        now: clock(),
        locale: current.locale,
        state: state,
      );
    }

    if (!before.ready) return neutral(WidgetSnapshotState.setupRequired);
    if (before.resetting) return neutral(WidgetSnapshotState.unavailable);
    try {
      final readStartedAt = clock();
      final history = await workouts.workoutHistoryStream.first;
      await prefs.reload();
      if (before != _context) return neutral(WidgetSnapshotState.unavailable);
      // getProfile deliberately falls back for damaged JSON. Unknown widget data
      // must not turn that fallback into a fabricated rank or a zero streak.
      final cachedProfile = UserProfile.fromJson(
        jsonDecode(prefs.getString('USER_PROFILE') ?? '')
            as Map<String, dynamic>,
      );
      final expectedOwner = before.scope.startsWith('user_')
          ? before.scope.substring(5)
          : null;
      if (expectedOwner != null &&
          cachedProfile.id != null &&
          cachedProfile.id != expectedOwner) {
        return neutral(WidgetSnapshotState.unavailable);
      }
      return const WidgetSnapshotBuilder().build(
        history: history,
        profile: auth.getProfile(),
        setupComplete: true,
        scope: before.scope,
        generation: before.generation,
        now: readStartedAt,
        locale: before.locale,
      );
    } catch (_) {
      return neutral(WidgetSnapshotState.unavailable);
    }
  }
}
