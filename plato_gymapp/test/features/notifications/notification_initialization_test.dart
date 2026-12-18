import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plato_gymapp/core/database/app_database.dart';
import 'package:plato_gymapp/features/auth/domain/repositories/auth_repository.dart';
import 'package:plato_gymapp/features/workout/data/models/workout_models.dart';
import 'package:plato_gymapp/features/workout/data/repositories/workout_repository.dart';
import 'package:plato_gymapp/features/notifications/application/notification_coordinator.dart';

class StartupDatabase extends Fake implements AppDatabase {}

class StartupAuth extends Fake implements AuthRepository {
  @override
  String? get currentUserId => null;
}

class StartupWorkouts extends Fake implements WorkoutRepository {
  @override
  Stream<List<WorkoutSession>> get workoutHistoryStream => const Stream.empty();
  @override
  Stream<List<ScheduledWorkout>> get scheduledWorkoutsStream =>
      const Stream.empty();
  @override
  Stream<List<WorkoutSession>> get routinesStream => const Stream.empty();
}

class WaitingNotifications extends NotificationCoordinator {
  bool failSynchronously = false;
  final started = Completer<void>();
  final pending = Completer<void>();
  WaitingNotifications(SharedPreferences prefs)
    : super(
        StartupDatabase(),
        prefs,
        StartupWorkouts(),
        StartupAuth(),
        clock: () async => DateTime(2026, 12, 14),
      );
  @override
  Future<void> reconcileNow() {
    started.complete();
    if (failSynchronously) throw StateError('Controlled immediate failure');
    return pending.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late WaitingNotifications service;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'notification_enabled': false});
    prefs = await SharedPreferences.getInstance();
    service = WaitingNotifications(prefs);
  });
  tearDown(() => service.dispose());

  test('Default initialization still waits for OS reconciliation', () async {
    var finished = false;
    final initialization = service.initialize().then((_) => finished = true);
    await service.started.future;
    expect(finished, isFalse);
    service.pending.complete();
    await initialization;
    expect(finished, isTrue);
  });

  test(
    'Foreground setup completes while a delivery lease is pending',
    () async {
      await service
          .initialize(waitForInitialReconcile: false)
          .timeout(const Duration(seconds: 1));
      expect(service.started.isCompleted, isTrue);
      expect(service.pending.isCompleted, isFalse);
      expect(
        service.enabled,
        isFalse,
      ); // Stored preferences are ready before UI boot.
      expect(NotificationCoordinator.instance, same(service));
      expect(
        prefs.getInt('notification_last_app_opened_at'),
        DateTime(2026, 12, 14).millisecondsSinceEpoch,
      );
      service.pending.complete();
      await Future<void>.delayed(Duration.zero);
    },
  );

  for (final wait in [true, false]) {
    test('Immediate reconciliation errors stay handled, wait=$wait', () async {
      service.failSynchronously = true;
      await service.initialize(waitForInitialReconcile: wait);
      await Future<void>.delayed(Duration.zero);
    });
    test('Initial reconciliation errors stay handled, wait=$wait', () async {
      final initialization = service.initialize(waitForInitialReconcile: wait);
      await service.started.future;
      service.pending.completeError(
        StateError('Controlled scheduling failure'),
      );
      await initialization;
      await Future<void>.delayed(Duration.zero);
    });
  }
}
