import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_motion.dart';
import 'package:plato_gymapp/core/designsystem/components/gym_shake_wrapper.dart';
import 'package:plato_gymapp/core/navigation/main_scaffold.dart';

Widget _host(Widget child, {bool reduced = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduced),
    child: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('tab announces its label and selection and supports keyboard', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      _host(
        MainTabNavigationItem(
          label: 'Workout',
          index: 0,
          animVal: 0,
          unselectedIcon: Icons.fitness_center,
          selectedIcon: Icons.fitness_center,
          activeIconColor: Colors.blue,
          inactiveIconColor: Colors.grey,
          onTap: () => taps++,
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('Workout'));
    expect(
      node.getSemanticsData().flagsCollection.isSelected.toBoolOrNull(),
      isTrue,
    );
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(tester.getSize(find.byType(InkWell)), const Size(64, 48));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
    semantics.dispose();
  });

  for (final scope in [false, true]) {
    testWidgets('reduced motion interrupts ${scope ? 'scope' : 'entrance'}', (
      tester,
    ) async {
      final child = scope
          ? const GymMotionScope(
              startDelay: Duration.zero,
              duration: Duration(seconds: 2),
              child: GymMotionItem(child: Text('Ready')),
            )
          : const GymEntrance(
              duration: Duration(seconds: 2),
              child: Text('Ready'),
            );
      await tester.pumpWidget(_host(child));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(_host(child, reduced: true));
      expect(find.byType(Opacity), findsNothing);
    });
  }

  testWidgets('reduced motion cancels a pending entrance delay', (
    tester,
  ) async {
    const child = GymEntrance(
      delay: Duration(seconds: 2),
      child: Text('Ready'),
    );
    await tester.pumpWidget(_host(child));
    await tester.pump();
    await tester.pumpWidget(_host(child, reduced: true));
    expect(find.byType(Opacity), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('reduced motion interrupts an active value tween', (
    tester,
  ) async {
    final owner = GymMotionValue();
    double? painted;
    Widget visual() => GymStableValueBuilder(
      motionValue: owner,
      value: 1,
      duration: const Duration(seconds: 2),
      builder: (context, value, child) {
        painted = value;
        return const SizedBox();
      },
    );
    await tester.pumpWidget(_host(visual()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(painted, lessThan(1));
    await tester.pumpWidget(_host(visual(), reduced: true));
    expect(painted, 1);
  });

  testWidgets('chart retargets same timestamp values from the painted frame', (
    tester,
  ) async {
    Map<int, double>? painted;
    Widget visual(Map<int, double> values) => GymAnimatedChartValues(
      values: values,
      builder: (context, value) {
        painted = value;
        return const SizedBox();
      },
    );
    await tester.pumpWidget(_host(visual({1: 100})));
    await tester.pumpAndSettle();
    expect(painted![1], 100);
    await tester.pumpWidget(_host(visual({1: 200})));
    expect(painted![1], 100);
    await tester.pump(const Duration(milliseconds: 100));
    final before = painted![1]!;
    expect(before, greaterThan(100));
    await tester.pumpWidget(_host(visual({1: 50, 2: 10})));
    expect(painted![1], closeTo(before, 0.001));
    await tester.pumpAndSettle();
    expect(painted, {1: 50.0, 2: 10.0});
    await tester.pumpWidget(_host(visual({1: 50, 2: 10})));
    expect(painted, {1: 50.0, 2: 10.0});
  });

  testWidgets('chart reaches the real values immediately with reduced motion', (
    tester,
  ) async {
    double? painted;
    Widget visual() => GymAnimatedChartValues(
      values: const {1: 100},
      builder: (context, values) {
        painted = values[1];
        return const SizedBox();
      },
    );
    await tester.pumpWidget(_host(visual()));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(_host(visual(), reduced: true));
    expect(painted, 100);
    await tester.pumpWidget(_host(visual()));
    expect(painted, 100);
  });

  testWidgets(
    'chart identities distinguish ranks recorded at the same instant',
    (tester) async {
      Map<(int, int), double>? painted;
      await tester.pumpWidget(
        _host(
          GymAnimatedChartValues(
            values: const {(1, 2): 100.0, (1, 3): 200.0},
            builder: (context, values) {
              painted = values;
              return const SizedBox();
            },
          ),
          reduced: true,
        ),
      );
      expect(painted, {(1, 2): 100.0, (1, 3): 200.0});
    },
  );

  testWidgets('iOS reduce motion keeps validation feedback static', (
    tester,
  ) async {
    tester.binding.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(reduceMotion: true);
    addTearDown(
      tester.binding.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await tester.pumpWidget(
      _host(const GymShakeWrapper(hasError: false, child: Text('Error'))),
    );
    await tester.pumpWidget(
      _host(const GymShakeWrapper(hasError: true, child: Text('Error'))),
    );
    expect(
      find.descendant(
        of: find.byType(GymShakeWrapper),
        matching: find.byType(Transform),
      ),
      findsNothing,
    );
    expect(find.text('Error'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
  });
}
