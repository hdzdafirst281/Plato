import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/features/home_widgets/application/widget_snapshot_presentation.dart';
import 'package:plato_gymapp/features/home_widgets/domain/widget_snapshot_builder.dart';
import 'package:plato_gymapp/i18n/strings.g.dart';
import 'package:plato_gymapp/i18n/translation_helper.dart';
import 'package:plato_gymapp/features/gamification/domain/rank_calculator.dart';

import 'widget_snapshot_test.dart' as f;

void main() {
  test('Both locales resolve all eight saved ranks and widget semantics', () {
    for (final locale in ['vi', 'en']) {
      final t = (locale == 'vi' ? AppLocale.vi : AppLocale.en).build();
      for (final rank in RankConfig.hierarchy) {
        final snapshot = const WidgetSnapshotBuilder().build(
          history: [f.workout(f.monday)],
          profile: f.profile.copyWith(activeRankId: rank.id),
          setupComplete: true,
          scope: 'local-test',
          generation: 0,
          now: f.monday,
          locale: locale,
        );
        final labels =
            WidgetSnapshotPresentation.encode(snapshot)['labels'] as Map;
        expect(labels['rank'], t.translateDynamic(rank.nameKey));
        expect(labels['body'], contains(t.home_widgets.state_active));
        expect(labels['body'], isNot(contains('{')));
        expect(labels['quick'], t.home_widgets.btn_quick_workout);
        expect(labels['unit'], locale == 'vi' ? 'tuần' : 'wk');
      }
    }
  });

  test('Unknown data speaks setup state without pretending to have a rank', () {
    final labels =
        WidgetSnapshotPresentation.encode(f.build([], setup: false))['labels']
            as Map;
    expect(labels['rank'], isEmpty);
    expect(labels['body'], contains('Hoàn tất thiết lập Plato'));
    expect(labels['body'], isNot(contains('Chuỗi 0')));
  });
}
