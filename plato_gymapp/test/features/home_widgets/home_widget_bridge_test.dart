import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/features/home_widgets/data/home_widget_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const codec = StandardMethodCodec();
  Future<Object?> refresh() {
    final result = Completer<Object?>();
    ServicesBinding.instance.channelBuffers.push(
      HomeWidgetBridge.channel.name,
      codec.encodeMethodCall(const MethodCall('refresh')),
      (reply) {
        result.complete(codec.decodeEnvelope(reply!));
      },
    );
    return result.future;
  }

  setUp(HomeWidgetBridge.initialize);
  tearDown(() => HomeWidgetBridge.foregroundRefresh = null);
  test('A job waits for the live engine to publish', () async {
    final done = Completer<void>();
    HomeWidgetBridge.foregroundRefresh = () => done.future;
    var completed = false;
    final result = refresh().then((value) {
      completed = true;
      return value;
    });
    await Future<void>.delayed(Duration.zero);
    expect(completed, isFalse);
    done.complete();
    expect(await result, isTrue);
  });
  test('Engine still booting requests retry', () async {
    expect(await refresh(), isFalse);
  });
  test('A failed foreground read requests retry', () async {
    HomeWidgetBridge.foregroundRefresh = () async =>
        throw StateError('read failure');
    expect(await refresh(), isFalse);
  });
}
