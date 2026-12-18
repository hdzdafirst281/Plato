import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plato_gymapp/features/auth/data/models/user_models.dart';
import 'package:plato_gymapp/features/auth/domain/repositories/auth_repository.dart';
import 'package:plato_gymapp/features/home_widgets/application/widget_snapshot_reader.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/features/workout/data/repositories/workout_repository.dart';

import 'widget_snapshot_test.dart' as fixtures;

class LocalAuth extends Fake implements AuthRepository {
  UserProfile profile = fixtures.profile;
  String? user;
  @override
  UserProfile getProfile() => profile;
  @override
  String? get currentUserId => user;
}

class LocalHistory extends Fake implements WorkoutRepository {
  int reads = 0;
  Future<List<WorkoutSession>> Function() load = () async => [];
  @override
  Stream<List<WorkoutSession>> get workoutHistoryStream {
    reads++;
    return Stream.fromFuture(load());
  }
}

void main() {
  late SharedPreferences prefs;
  late LocalAuth auth;
  late LocalHistory history;
  late WidgetSnapshotReader reader;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'isFirstRun': false,
      'USER_PROFILE': jsonEncode(fixtures.profile.toJson()),
      'app_lang': 'vi',
      'home_widget_scope': 'local-test',
      'home_widget_generation': 3,
    });
    prefs = await SharedPreferences.getInstance();
    auth = LocalAuth();
    history = LocalHistory();
    reader = WidgetSnapshotReader(
      auth: auth,
      workouts: history,
      prefs: prefs,
      clock: () => fixtures.monday,
    );
  });

  test('repository history and stored rank feed one local snapshot', () async {
    history.load = () async => [fixtures.workout(fixtures.monday)];
    final before = prefs.getKeys().toSet();
    final result = await reader.read();
    expect(result.weeklyStreak, 1);
    expect(result.activeRankId, 5);
    expect(result.scope, 'local-test');
    expect(result.locale, 'vi');
    expect(prefs.getKeys(), before);
  });

  test('setup or account reset must not read history', () async {
    await prefs.setBool('isFirstRun', true);
    expect((await reader.read()).state, WidgetSnapshotState.setupRequired);
    expect(history.reads, 0);
    await prefs.setBool('isFirstRun', false);
    await prefs.setBool('home_widget_resetting', true);
    expect((await reader.read()).hasData, isFalse);
    expect(history.reads, 0);
  });

  test(
    'malformed local profile cannot expose repository default as real rank',
    () async {
      await prefs.setString('USER_PROFILE', '{');
      expect((await reader.read()).state, WidgetSnapshotState.unavailable);
      expect((await reader.read()).activeRankId, isNull);
    },
  );

  test('DB failure is unknown; no fake zero', () async {
    history.load = () async => throw StateError('database unavailable');
    expect((await reader.read()).weeklyStreak, isNull);
  });

  test('Notification reset does not disable a widget local read', () async {
    await prefs.setBool('notification_resetting', true);
    final snapshot = await reader.read();
    expect(snapshot.hasData, isTrue);
    expect(history.reads, 1);
  });

  test(
    'Cached profile from a different authenticated owner is unknown',
    () async {
      auth.user = 'new-user';
      await prefs.setString(
        'USER_PROFILE',
        jsonEncode(fixtures.profile.copyWith(id: 'old-user').toJson()),
      );
      final snapshot = await reader.read();
      expect(snapshot.state, WidgetSnapshotState.unavailable);
      expect(snapshot.activeRankId, isNull);
    },
  );

  for (final key in [
    'home_widget_scope',
    'home_widget_generation',
    'app_lang',
  ]) {
    test('discard history if $key changes during local read', () async {
      final pending = Completer<List<WorkoutSession>>();
      history.load = () => pending.future;
      final read = reader.read();
      while (history.reads == 0) {
        await Future<void>.delayed(Duration.zero);
      }
      if (key == 'home_widget_generation') {
        await prefs.setInt(key, 4);
      } else {
        await prefs.setString(key, key == 'app_lang' ? 'en' : 'new-account');
      }
      pending.complete([fixtures.workout(fixtures.monday)]);
      final result = await read;
      expect(result.hasData, isFalse);
      if (key == 'home_widget_scope') expect(result.scope, 'new-account');
    });
  }

  test(
    'read latest saved rank after async history; never recalculate it',
    () async {
      history.load = () async {
        auth.profile = fixtures.profile.copyWith(activeRankId: 8);
        await prefs.setString(
          'USER_PROFILE',
          jsonEncode(auth.profile.toJson()),
        );
        return [fixtures.workout(fixtures.monday)];
      };
      expect((await reader.read()).activeRankId, 8);
    },
  );
}
