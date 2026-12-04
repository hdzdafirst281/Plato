import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/core/database/entities.dart';
import 'package:plato_gymapp/core/database/enums.dart';
import 'package:plato_gymapp/features/workout/data/repositories/exercise_repository.dart';
import 'package:plato_gymapp/features/workout/presentation/bloc/exercise_library_cubit.dart';

class _Repository implements ExerciseRepository {
  final controller = StreamController<List<Exercise>>();
  @override
  Stream<List<Exercise>> get exercisesStream => controller.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('initial loading ends only after an actual library result', () async {
    final repo = _Repository();
    final cubit = ExerciseLibraryCubit(repo);
    expect(cubit.state.loadStatus, ExerciseLibraryLoadStatus.loading);
    repo.controller.add([]);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.loadStatus, ExerciseLibraryLoadStatus.ready);
    expect(cubit.state.exercises, isEmpty);
    await cubit.close();
    expect(repo.controller.hasListener, isFalse);
    await repo.controller.close();
  });

  test(
    'stream errors are distinguished from empty data and retain last data',
    () async {
      final repo = _Repository();
      final cubit = ExerciseLibraryCubit(repo);
      repo.controller.addError(StateError('unavailable'));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.loadStatus, ExerciseLibraryLoadStatus.error);
      final exercise = Exercise(
        id: 'one',
        name: 'Squat',
        type: ExerciseType.REPS_ONLY,
        isDeleted: false,
      );
      repo.controller.add([exercise]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.loadStatus, ExerciseLibraryLoadStatus.ready);
      repo.controller.addError(StateError('later failure'));
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.loadStatus, ExerciseLibraryLoadStatus.error);
      expect(cubit.state.exercises.single.id, 'one');
      repo.controller.add([exercise]);
      await Future<void>.delayed(Duration.zero);
      expect(cubit.state.loadStatus, ExerciseLibraryLoadStatus.ready);
      await cubit.close();
      await repo.controller.close();
    },
  );
}
