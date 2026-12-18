import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/core/database/enums.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_animated_progress_bar.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_motion.dart';
import 'package:plato_gymapp/core/designsystem/theme/app_theme.dart';
import 'package:plato_gymapp/features/workout/domain/major_muscle_recovery_projection.dart';
import 'package:plato_gymapp/features/workout/presentation/components/workout_components.dart';
import 'package:plato_gymapp/i18n/strings.g.dart';
import 'package:plato_gymapp/i18n/translation_helper.dart';

class LayoutProjection extends Fake implements MajorMuscleRecoveryProjection {
  final int percent;
  LayoutProjection(this.percent);
  @override
  int percentageAt(MajorMuscleGroup muscle, DateTime at) => percent;
  @override
  DateTime? thresholdAt(
    MajorMuscleGroup muscle,
    int threshold, {
    DateTime? from,
  }) => (from ?? DateTime.now()).add(Duration(hours: percent == 100 ? 0 : 1));
}

Widget host(Widget child, double width, double scale) => MaterialApp(
  theme: ThemeData(extensions: const [gymColorsLight]),
  home: MediaQuery(
    // A wide window can still contain a very narrow dashboard card.
    data: MediaQueryData(
      size: const Size(1200, 900),
      textScaler: TextScaler.linear(scale),
      disableAnimations: true,
    ),
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

void main() {
  tearDown(() => LocaleSettings.setLocale(AppLocale.en));
  for (final locale in AppLocale.values) {
    for (final scale in [1.0, 2.0]) {
      for (final width in [91.3, 172.0, 600.0]) {
        testWidgets('Recovery row $locale width=$width scale=$scale', (
          tester,
        ) async {
          LocaleSettings.setLocale(locale);
          final data = RecoveryUIData(
            'muscles.chest',
            MajorMuscleGroup.CHEST,
            LayoutProjection(55),
          );
          await tester.pumpWidget(
            host(
              SegmentedRecoveryBar(
                recoveryUIDataItem: data,
                labelWidth: 35.2,
                motionValue: GymMotionValue(),
              ),
              width,
              scale,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text(t.translateDynamic(data.label)), findsOneWidget);
          expect(find.text('55%'), findsOneWidget);
          expect(find.text('01:00:00'), findsOneWidget);
          final bar = tester.getRect(find.byType(GymAnimatedProgressBar));
          expect(bar.width, greaterThan(0));
          expect(bar.left, greaterThanOrEqualTo(0));
          expect(bar.right, lessThanOrEqualTo(width + .1));
          // Text stays wholly inside the countdown bar, even at large text scale.
          final countdown = tester.getRect(find.text('01:00:00'));
          expect(countdown.left, greaterThanOrEqualTo(bar.left - .1));
          expect(countdown.right, lessThanOrEqualTo(bar.right + .1));
          expect(countdown.height, lessThanOrEqualTo(bar.height + .1));
          await tester.pumpWidget(const SizedBox());
        });
      }
      testWidgets('Recovery chart $locale narrow card scale=$scale', (
        tester,
      ) async {
        LocaleSettings.setLocale(locale);
        final data =
            [
                  MajorMuscleGroup.CHEST,
                  MajorMuscleGroup.BACK,
                  MajorMuscleGroup.LEGS,
                  MajorMuscleGroup.SHOULDERS,
                  MajorMuscleGroup.ARMS,
                  MajorMuscleGroup.CORE,
                ]
                .map(
                  (muscle) => RecoveryUIData(
                    'muscles.${muscle.name.toLowerCase()}',
                    muscle,
                    LayoutProjection(100),
                  ),
                )
                .toList();
        await tester.pumpWidget(
          host(
            RecoveryBarChart(
              recoveryDataList: data,
              motionValueFor: (_) => GymMotionValue(),
            ),
            123.3,
            scale,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('100%'), findsNWidgets(6));
        for (final row in data) {
          expect(find.text(t.translateDynamic(row.label)), findsOneWidget);
        }
        expect(find.byType(GymAnimatedProgressBar), findsNWidgets(6));
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
