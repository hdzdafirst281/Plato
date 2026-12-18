import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/core/database/app_database.dart';
import 'package:plato_gymapp/core/database/daos.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/features/workout/data/repositories/workout_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HistoryDao extends Fake implements WorkoutDao {
  int reads = 0;
  final pending = <Completer<List<WorkoutSessionEntity>>>[];
  @override
  Future<List<WorkoutSessionEntity>> getAllHistory() {
    reads++;
    final result = Completer<List<WorkoutSessionEntity>>();
    pending.add(result);
    return result.future;
  }
}

class HistoryDatabase extends Fake implements AppDatabase {
  final HistoryDao history;
  final changes = StreamController<String>.broadcast();
  HistoryDatabase(this.history);
  @override
  WorkoutDao get workoutDao => history;
  @override
  Stream<String> get workoutHistoryChanges => changes.stream;
}

class HistoryClient extends Fake implements SupabaseClient {}

WorkoutSessionEntity row(int index, {String? payload}) => WorkoutSessionEntity(
  id: '$index',
  routineId: 'routine',
  programName: 'program',
  name: 'Workout',
  startTime: index,
  endTime: index.isEven ? index + 1 : null,
  durationSeconds: 60,
  totalCaloriesBurned: 20,
  totalVolume: 100,
  totalSets: 1,
  rpe: 7,
  xpEarned: 5,
  prCount: 1,
  payloadJson: payload ?? jsonEncode({'notes': 'Note $index', 'exercises': []}),
  syncStatus: 'SYNCED',
  updatedAt: index + 2,
  isDeleted: index.isOdd,
);

Future<void> tick() => Future<void>.delayed(Duration.zero);

void main() {
  late HistoryDao dao;
  late HistoryDatabase db;
  late WorkoutRepository repository;
  setUp(() {
    dao = HistoryDao();
    db = HistoryDatabase(dao);
    repository = WorkoutRepository(db, HistoryClient());
  });
  tearDown(() async => db.changes.close());

  test(
    'concurrent subscribers share one query but own separate mutable lists',
    () async {
      final stream = repository.workoutHistoryStream;
      expect(stream.isBroadcast, isTrue);
      final a = repository.workoutHistoryStream.first;
      final b = repository.workoutHistoryStream.first;
      await tick();
      expect(dao.reads, 1);
      dao.pending[0].complete([row(2)]);
      final first = await a;
      final second = await b;
      first.clear();
      expect(second.single.id, '2');
      final fresh = stream.first;
      await tick();
      expect(dao.reads, 2, reason: 'No completed history is replayed');
      dao.pending[1].complete([row(3)]);
      expect((await fresh).single.id, '3');
    },
  );

  test('the same stream still supports multiple broadcast listeners', () async {
    final stream = repository.workoutHistoryStream;
    final a = stream.first;
    final b = stream.first;
    await tick();
    expect(dao.reads, 1);
    dao.pending[0].complete([row(2)]);
    expect((await a).single.id, '2');
    expect((await b).single.id, '2');
  });

  test(
    'commit during an in-flight read starts a distinct query for new callers',
    () async {
      final a = repository.workoutHistoryStream.first;
      await tick();
      db.changes.add('workout_history_local');
      await tick();
      final b = repository.workoutHistoryStream.first;
      await tick();
      expect(dao.reads, 2);
      dao.pending[0].complete([row(2)]);
      expect((await a).single.id, '2');
      final c = repository.workoutHistoryStream.first;
      await tick();
      expect(
        dao.reads,
        2,
        reason: 'Old completion must not clear newer in-flight work',
      );
      dao.pending[1].complete([row(4)]);
      expect((await b).single.id, '4');
      expect((await c).single.id, '4');
    },
  );

  test(
    'mutation during the first query is delivered after initial history',
    () async {
      final received = <String>[];
      final subscription = repository.workoutHistoryStream.listen(
        (rows) => received.add(rows.single.id),
      );
      await tick();
      db.changes.add('workout_history_local');
      await tick();
      dao.pending[0].complete([row(2)]);
      await tick();
      expect(dao.reads, 2);
      dao.pending[1].complete([row(4)]);
      await tick();
      expect(received, ['2', '4']);
      await subscription.cancel();
    },
  );

  test(
    'large decode preserves fields; malformed read does not poison next caller',
    () async {
      final large = repository.workoutHistoryStream.first;
      await tick();
      dao.pending[0].complete(List.generate(1000, row));
      final decoded = await large;
      expect(decoded, hasLength(1000));
      expect(decoded[999].endTime, isNull);
      expect(decoded[999].isDeleted, isTrue);
      expect(decoded[999].sessionPayload.notes, 'Note 999');
      expect(decoded[999].routineId, 'routine');
      expect(decoded[999].totalDurationSeconds, 60);
      expect(decoded[999].xpEarned, 5);
      final bad = repository.workoutHistoryStream.first;
      final badCheck = expectLater(bad, throwsFormatException);
      await tick();
      dao.pending[1].complete(List.generate(1000, (i) => row(i, payload: '{')));
      await badCheck;
      final next = repository.workoutHistoryStream.first;
      await tick();
      dao.pending[2].complete([row(1)]);
      expect((await next).single.id, '1');
    },
  );
}
