import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:plato_gymapp/core/di/injection.dart';
import 'package:plato_gymapp/core/designsystem/theme/app_theme.dart';
import 'package:plato_gymapp/features/auth/presentation/screens/custom_splash_screen.dart';

void main() {
  tearDown(() async {
    await getIt.reset();
  });

  Future<void> open(
    WidgetTester tester, {
    required bool firstRun,
    double scale = 1,
  }) async {
    SharedPreferences.setMockInitialValues({'isFirstRun': firstRun});
    getIt.registerSingleton<SharedPreferences>(
      await SharedPreferences.getInstance(),
    );
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const CustomSplashScreen(),
        ),
        GoRoute(
          path: '/workout',
          builder: (context, state) => const Scaffold(body: Text('Workout')),
        ),
        GoRoute(
          path: '/onboarding',
          builder: (context, state) => const Scaffold(body: Text('Onboarding')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('returning user navigates without waiting for logo animation', (
    tester,
  ) async {
    await open(tester, firstRun: false);
    expect(find.text('Workout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'first run shows language choices immediately and fits large text',
    (tester) async {
      await open(tester, firstRun: true, scale: 3);
      expect(find.text('English'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('English'));
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(getIt<SharedPreferences>().getString('app_lang'), 'en');
      expect(find.text('Onboarding'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
