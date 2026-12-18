import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plato_gymapp/features/home_widgets/data/home_widget_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('home_widget');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  for (final names in [
    ['.widgets.SquareProvider', '.widgets.CompactProvider'],
    HomeWidgetGateway.providers,
  ]) {
    test('Installed providers are recognized as ${names.first}', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getInstalledWidgets');
        return names
            .map((name) => {'widgetId': 1, 'androidClassName': name})
            .toList();
      });
      expect(await HomeWidgetGateway().hasWidgets(), isTrue);
    });
  }
  test(
    'Unrelated or missing provider names do not trigger database reads',
    () async {
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => [
          {
            'widgetId': 1,
            'androidClassName': 'other.app.widgets.SquareProvider',
          },
          {'widgetId': 2},
        ],
      );
      expect(await HomeWidgetGateway().hasWidgets(), isFalse);
    },
  );
}
