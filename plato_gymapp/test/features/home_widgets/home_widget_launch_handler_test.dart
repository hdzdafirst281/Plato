import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/features/home_widgets/application/home_widget_launch_handler.dart';

void main() {
  late HomeWidgetLaunchHandler handler;
  var now = DateTime(2026, 12, 8, 12);
  HomeWidgetLaunch request(
    String nonce, {
    String scope = 'user_a',
    int generation = 1,
    HomeWidgetAction action = HomeWidgetAction.startEmptyWorkout,
  }) => HomeWidgetLaunch(action, nonce, scope, generation);
  setUp(() {
    now = DateTime(2026, 12, 8, 12);
    handler = HomeWidgetLaunchHandler(clock: () => now);
  });
  tearDown(() => handler.dispose());

  test('Malformed or unknown native actions never become routes', () {
    for (final value in [
      null,
      {},
      {'action': '/log_workout', 'nonce': 'n', 'scope': '', 'generation': 0},
      {
        'action': 'startEmptyWorkout',
        'nonce': '',
        'scope': '',
        'generation': 0,
      },
      {'action': 'openWorkout', 'nonce': 'n', 'scope': 'u', 'generation': '1'},
    ]) {
      expect(HomeWidgetLaunch.parse(value), isNull);
    }
    expect(
      HomeWidgetLaunch.parse({
        'action': 'openWorkout',
        'nonce': 'n',
        'scope': 'u',
        'generation': 1,
      })!.action,
      HomeWidgetAction.openWorkout,
    );
  });

  test(
    'Waits for readiness and consumes initial/event duplicates once',
    () async {
      var starts = 0;
      handler.accept(request('n'));
      handler.accept(request('n'));
      await handler.drain(
        ready: false,
        scope: 'user_a',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      expect(starts, 0);
      expect(handler.hasPending, isTrue);
      await handler.drain(
        ready: true,
        scope: 'user_a',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      handler.accept(request('n'));
      await handler.drain(
        ready: true,
        scope: 'user_a',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      expect(starts, 1);
    },
  );

  test(
    'Permission/conflict flow blocks double taps; later deliberate tap still works',
    () async {
      var starts = 0;
      final permission = Completer<void>();
      handler.accept(request('first'));
      final flow = handler.drain(
        ready: true,
        scope: 'user_a',
        generation: 1,
        execute: (_) async {
          starts++;
          await permission.future;
        },
      );
      handler.accept(request('during-dialog'));
      expect(handler.hasPending, isFalse);
      permission.complete();
      await flow;
      handler.accept(request('rapid-after'));
      await handler.drain(
        ready: true,
        scope: 'user_a',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      expect(starts, 1);
      now = now.add(const Duration(seconds: 1));
      handler.accept(request('later'));
      await handler.drain(
        ready: true,
        scope: 'user_a',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      expect(starts, 2);
    },
  );

  test('Account or generation changes discard a queued action', () async {
    var starts = 0;
    handler.accept(request('old-account'));
    await handler.drain(
      ready: true,
      scope: 'user_b',
      generation: 1,
      execute: (_) async {
        starts++;
      },
    );
    handler.accept(request('old-generation'));
    await handler.drain(
      ready: true,
      scope: 'user_a',
      generation: 2,
      execute: (_) async {
        starts++;
      },
    );
    expect(starts, 0);
    expect(handler.hasPending, isFalse);
  });

  test(
    'First-install intent still waits for setup before binding the new local scope',
    () async {
      var starts = 0;
      handler.accept(request('first-install', scope: '', generation: 0));
      await handler.drain(
        ready: false,
        scope: 'guest_new',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      expect(starts, 0);
      await handler.drain(
        ready: true,
        scope: 'guest_new',
        generation: 1,
        execute: (_) async {
          starts++;
        },
      );
      expect(starts, 1);
    },
  );

  test('Body action does not acquire the quick-workout cooldown', () async {
    final actions = <HomeWidgetAction>[];
    handler.accept(request('body', action: HomeWidgetAction.openWorkout));
    await handler.drain(
      ready: true,
      scope: 'user_a',
      generation: 1,
      execute: (a) async {
        actions.add(a);
      },
    );
    handler.accept(request('quick'));
    await handler.drain(
      ready: true,
      scope: 'user_a',
      generation: 1,
      execute: (a) async {
        actions.add(a);
      },
    );
    expect(actions, HomeWidgetAction.values);
  });

  test(
    'Failure releases the gate without replaying the failed request',
    () async {
      handler.accept(request('failure'));
      await expectLater(
        handler.drain(
          ready: true,
          scope: 'user_a',
          generation: 1,
          execute: (_) async {
            throw StateError('permission failed');
          },
        ),
        throwsStateError,
      );
      expect(handler.busy, isFalse);
      expect(handler.hasPending, isFalse);
    },
  );
}
