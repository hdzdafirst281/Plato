import '../../../i18n/strings.g.dart';
import '../../../i18n/translation_helper.dart';
import '../../gamification/domain/rank_calculator.dart';
import '../domain/widget_snapshot.dart';

/// All visible/accessible text comes from the Sheet-generated translations.
class WidgetSnapshotPresentation {
  static Map<String, Object?> encode(WidgetSnapshot snapshot) {
    final translations = (snapshot.locale == 'vi' ? AppLocale.vi : AppLocale.en)
        .build();
    final labels = translations.home_widgets;
    final status = switch (snapshot.state) {
      WidgetSnapshotState.setupRequired => labels.state_setup_required,
      WidgetSnapshotState.noHistory => labels.state_no_history,
      WidgetSnapshotState.pending => labels.state_pending,
      WidgetSnapshotState.active => labels.state_active,
      WidgetSnapshotState.unavailable => labels.state_unavailable,
    };
    final rank = snapshot.activeRankId == null
        ? ''
        : translations.translateDynamic(
            RankConfig.getRankById(snapshot.activeRankId!).nameKey,
          );
    final description = snapshot.hasData
        ? labels.semantics_streak(
            weeks: snapshot.weeklyStreak!,
            status: status,
            rank: rank,
          )
        : status;
    return {
      ...snapshot.toJson(),
      'labels': {
        'unit': labels.lbl_streak_unit,
        'quick': labels.btn_quick_workout,
        'rank': rank,
        'body': '$description ${labels.semantics_open_workout}',
        'quickAction': labels.semantics_start_empty_workout,
      },
    };
  }
}
