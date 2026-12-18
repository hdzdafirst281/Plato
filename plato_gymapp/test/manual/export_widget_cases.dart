// Explicit native-fixture export; not discovered by the regular *_test.dart suite.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/features/home_widgets/application/widget_snapshot_presentation.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot_builder.dart';
import '../features/home_widgets/widget_snapshot_test.dart' as f;

void main() {
  test('Export current-week, clearly labelled native fixtures', () {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final cases = <Map<String, Object?>>[];
    for (final locale in ['vi', 'en']) {
      for (final count in [0, 1, 12, 49, 50, 99, 100, 120, 999, 1000]) {
        for (final done in [false, true]) {
          final history = List.generate(
            count,
            (i) => f.workout(
              DateTime(
                monday.year,
                monday.month,
                monday.day - 7 * (i + (done ? 0 : 1)),
              ),
            ),
          );
          for (var rank = 1; rank <= 8; rank++) {
            final snapshot = const WidgetSnapshotBuilder().build(
              history: history,
              profile: f.profile.copyWith(activeRankId: rank),
              setupComplete: true,
              scope: 'native-fixture',
              generation: 0,
              now: now,
              locale: locale,
            );
            cases.add({
              'name': '${locale}_${count}_${done}_rank$rank',
              'expectedKnown': true,
              'snapshot': WidgetSnapshotPresentation.encode(snapshot),
            });
          }
        }
      }
    }
    for (final state in [
      WidgetSnapshotState.setupRequired,
      WidgetSnapshotState.unavailable,
    ]) {
      cases.add({
        'name': state.name,
        'expectedKnown': false,
        'snapshot': WidgetSnapshotPresentation.encode(
          WidgetSnapshot.neutral(
            scope: 'native-fixture',
            generation: 0,
            now: now,
            locale: 'vi',
            state: state,
          ),
        ),
      });
    }
    cases.add({
      'name': 'corrupt',
      'expectedKnown': false,
      'snapshot': {'version': 99},
    });
    cases.add({
      'name': 'expired',
      'expectedKnown': false,
      'snapshot': {
        ...cases[100]['snapshot'] as Map<String, Object?>,
        'validUntil': 1,
      },
    });
    final output = File(
      const String.fromEnvironment(
        'WIDGET_CASES_PATH',
        defaultValue: '../work/widget-qa/cases.json',
      ),
    );
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(jsonEncode(cases));
    // Explicit synthetic sessions only: no app database/preferences are read.
    File('${output.parent.path}/synthetic-history.json').writeAsStringSync(
      jsonEncode(
        List.generate(12, (index) {
          final workout = f.workout(
            DateTime(monday.year, monday.month, monday.day - 7 * index),
          );
          return {
            'id': 'widget-fixture-$index',
            'startTime': workout.startTime,
            'endTime': workout.endTime,
            'payloadJson': jsonEncode(workout.sessionPayload.toJson()),
          };
        }),
      ),
    );
    expect(cases.length, 324);
  });
}
