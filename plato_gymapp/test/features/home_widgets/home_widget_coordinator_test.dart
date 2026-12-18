import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plato_gymapp/features/auth/domain/repositories/auth_repository.dart';
import 'package:plato_gymapp/features/auth/data/models/user_models.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/features/workout/data/repositories/workout_repository.dart';
import 'package:plato_gymapp/features/home_widgets/application/home_widget_coordinator.dart';
import 'package:plato_gymapp/features/home_widgets/data/home_widget_gateway.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot_builder.dart';
import 'widget_snapshot_test.dart' as f;

class CoordinatorAuth extends Fake implements AuthRepository {
  String? user;
  final profiles = StreamController<UserProfile>.broadcast();
  @override
  String? get currentUserId => user;
  @override
  Stream<UserProfile> get profileUpdateStream => profiles.stream;
}

class CoordinatorHistory extends Fake implements WorkoutRepository {
  int subscriptions = 0;
  final history = StreamController<List<WorkoutSession>>.broadcast();
  @override
  Stream<List<WorkoutSession>> get workoutHistoryStream {
    subscriptions++;
    return history.stream;
  }
}

class RecordingWidgets extends HomeWidgetGateway {
  bool installed = true;
  int contexts = 0;
  final published = <WidgetSnapshot>[];
  @override
  Future<bool> hasWidgets() async => installed;
  @override
  Future<void> contextChanged() async {
    contexts++;
  }

  @override
  Future<void> publish(WidgetSnapshot snapshot) async {
    published.add(snapshot);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late CoordinatorAuth auth;
  late CoordinatorHistory history;
  late RecordingWidgets gateway;
  late HomeWidgetCoordinator service;
  late Future<WidgetSnapshot> Function() load;
  var reads = 0;
  var now = f.monday;
  WidgetSnapshot current() => const WidgetSnapshotBuilder().build(
    history: [f.workout(now)],
    profile: f.profile,
    setupComplete: true,
    scope: prefs.getString('home_widget_scope')!,
    generation: prefs.getInt('home_widget_generation')!,
    now: now,
    locale: prefs.getString('app_lang')!,
  );
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'isFirstRun': false,
      'app_lang': 'vi',
      'USER_PROFILE': jsonEncode(f.profile.toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    auth = CoordinatorAuth();
    history = CoordinatorHistory();
    gateway = RecordingWidgets();
    reads = 0;
    now = f.monday;
    load = () async {
      reads++;
      return current();
    };
    service = HomeWidgetCoordinator(
      prefs: prefs,
      auth: auth,
      workouts: history,
      gateway: gateway,
      enabled: true,
      clock: () => now,
      load: () => load(),
    );
  });
  tearDown(() async {
    await service.dispose();
    await auth.profiles.close();
    await history.history.close();
  });

  test(
    'No widgets means no extra history subscription or snapshot DB read',
    () async {
      gateway.installed = false;
      await service.initialize();
      await service.refreshNow();
      expect(reads, 0);
      expect(history.subscriptions, 0);
      expect(prefs.getString('home_widget_scope'), startsWith('guest_'));
    },
  );

  test(
    'One snapshot serves installed widgets; removing last widget stops reads',
    () async {
      await service.initialize();
      expect(reads, 1);
      expect(gateway.published.single.activeRankId, 5);
      expect(history.subscriptions, 1);
      gateway.installed = false;
      await service.refreshNow();
      expect(reads, 1);
      expect(history.history.hasListener, isFalse);
    },
  );

  test('History and stored-profile bursts are coalesced', () async {
    await service.initialize();
    history.history.add([]);
    auth.profiles.add(f.profile);
    auth.profiles.add(f.profile);
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(reads, 2);
    expect(gateway.published.length, 2);
  });

  for (final user in <String?>[null, 'member']) {
    test(
      'Initial/repeated account event preserves first read for $user',
      () async {
        await service.dispose();
        auth.user = user;
        final accounts = StreamController<String?>.broadcast();
        service = HomeWidgetCoordinator(
          prefs: prefs,
          auth: auth,
          workouts: history,
          gateway: gateway,
          enabled: true,
          clock: () => now,
          accountChanges: accounts.stream,
          load: () => load(),
        );
        final started = Completer<void>();
        final pending = Completer<WidgetSnapshot>();
        load = () {
          reads++;
          started.complete();
          return pending.future;
        };
        final initialization = service.initialize();
        await started.future;
        accounts.add(user);
        accounts.add(user);
        await Future<void>.delayed(Duration.zero);
        pending.complete(current());
        await initialization;
        expect(gateway.published, hasLength(1));
        expect(reads, 1);
        await accounts.close();
      },
    );
  }

  test(
    'A different account still invalidates an in-flight first read',
    () async {
      await service.dispose();
      final accounts = StreamController<String?>.broadcast();
      service = HomeWidgetCoordinator(
        prefs: prefs,
        auth: auth,
        workouts: history,
        gateway: gateway,
        enabled: true,
        clock: () => now,
        accountChanges: accounts.stream,
        load: () => load(),
      );
      final started = Completer<void>();
      final pending = Completer<WidgetSnapshot>();
      load = () {
        started.complete();
        return pending.future;
      };
      final initialization = service.initialize();
      await started.future;
      final old = current();
      auth.user = 'other';
      accounts.add('other');
      await Future<void>.delayed(Duration.zero);
      pending.complete(old);
      await initialization;
      expect(gateway.published, isEmpty);
      load = () async => current();
      await Future<void>.delayed(const Duration(milliseconds: 350));
      expect(gateway.published.single.scope, 'user_other');
      await accounts.close();
    },
  );

  test('Table invalidations do not query and hydrate history twice', () async {
    await service.dispose();
    final changes = StreamController<String>.broadcast();
    service = HomeWidgetCoordinator(
      prefs: prefs,
      auth: auth,
      workouts: history,
      gateway: gateway,
      enabled: true,
      clock: () => now,
      historyChanges: changes.stream,
      load: () => load(),
    );
    await service.initialize();
    expect(history.subscriptions, 0);
    changes.add('workout_history_local');
    changes.add('workout_history_local');
    await Future<void>.delayed(const Duration(milliseconds: 350));
    expect(reads, 2);
    await changes.close();
  });

  test(
    'In-flight old-account read cannot publish after invalidation',
    () async {
      auth.user = 'old';
      await service.initialize();
      final old = current();
      final pending = Completer<WidgetSnapshot>();
      final started = Completer<void>();
      load = () {
        started.complete();
        return pending.future;
      };
      final refresh = service.refreshNow();
      await started.future;
      await service.beginAccountTransition(wipe: true);
      expect(prefs.getBool('home_widget_resetting'), isTrue);
      expect(
        prefs.getInt('home_widget_generation'),
        greaterThan(old.generation),
      );
      pending.complete(old);
      await refresh;
      expect(gateway.published.length, 1);
      auth.user = 'new';
      load = () async => current();
      await service.completeLocalWipe();
      await service.endAccountTransition();
      expect(gateway.published.last.scope, 'user_new');
      expect(prefs.getBool('home_widget_resetting'), isNull);
    },
  );

  test('Older queued refreshes do not replace a newer request', () async {
    await service.initialize();
    final old = current();
    final pending = Completer<WidgetSnapshot>();
    final started = Completer<void>();
    load = () {
      started.complete();
      return pending.future;
    };
    final first = service.refreshNow();
    await started.future;
    final second = service.refreshNow();
    load = () async => current();
    pending.complete(old);
    await first;
    await second;
    expect(gateway.published.length, 2);
  });

  test('Notification reset/toggle does not suspend widget refresh', () async {
    await prefs.setBool('notification_resetting', true);
    await prefs.setBool('notification_enabled', false);
    await service.initialize();
    expect(gateway.published.length, 1);
  });

  test(
    'Locale change invalidates the native context before publishing translated data',
    () async {
      await service.initialize();
      final previousContexts = gateway.contexts;
      await prefs.setString('app_lang', 'en');
      await service.refreshNow();
      expect(gateway.contexts, greaterThan(previousContexts));
      expect(gateway.published.last.locale, 'en');
    },
  );

  test(
    'A failed account wipe stays neutral until a later wipe succeeds',
    () async {
      await service.initialize();
      final publications = gateway.published.length;
      await service.beginAccountTransition(wipe: true);
      await service.markResetFailed();
      await service.endAccountTransition();
      await service.refreshNow();
      expect(prefs.getBool('home_widget_resetting'), isTrue);
      expect(prefs.getBool('home_widget_reset_failed'), isTrue);
      expect(gateway.published.length, publications);
      await service.beginAccountTransition(wipe: true);
      await service.completeLocalWipe();
      await service.endAccountTransition();
      expect(prefs.getBool('home_widget_reset_failed'), isNull);
      expect(gateway.published.length, publications + 1);
    },
  );

  test('An interrupted wipe remains neutral after process restart', () async {
    await prefs.setBool('home_widget_wipe_pending', true);
    await prefs.setBool('home_widget_resetting', true);
    await service.initialize();
    expect(prefs.getBool('home_widget_reset_failed'), isTrue);
    expect(gateway.published, isEmpty);
    expect(reads, 0);
  });
}
