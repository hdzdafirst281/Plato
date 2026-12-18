import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import '../application/widget_snapshot_presentation.dart';
import '../domain/widget_snapshot.dart';

/// One UI channel for native lifecycle/launch events; HomeWidget also works headless.
class HomeWidgetBridge {
  static const channel = MethodChannel('vn.zenithas.plato/home_widgets');
  static final events = StreamController<MethodCall>.broadcast();
  static Future<void> Function()? foregroundRefresh;
  static bool _initialized = false;
  static void initialize() {
    if (_initialized) return;
    _initialized = true;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'refresh') {
        final refresh = foregroundRefresh;
        if (refresh == null) return false;
        try {
          await refresh();
          return true;
        } catch (_) {
          return false;
        }
      }
      events.add(call);
      return null;
    });
  }
}

class HomeWidgetGateway {
  static const candidateKey = 'plato_widget_candidate_v1';
  static const providers = [
    'vn.zenithas.plato.widgets.SquareProvider',
    'vn.zenithas.plato.widgets.CompactProvider',
  ];

  // ComponentName.shortClassName is relative in the main package, but fully
  // qualified in verification builds with an applicationId suffix.
  static bool isProvider(String? name) => providers.any(
    (provider) =>
        name == provider ||
        name == provider.substring('vn.zenithas.plato'.length),
  );

  Future<bool> hasWidgets() async => (await HomeWidget.getInstalledWidgets())
      .any((widget) => isProvider(widget.androidClassName));

  Future<void> contextChanged() async {
    await HomeWidgetBridge.channel.invokeMethod<void>('contextChanged');
  }

  Future<void> publish(WidgetSnapshot snapshot) async {
    final candidate = {
      ...WidgetSnapshotPresentation.encode(snapshot),
      // Native promotes candidates by read-start order across UI/headless engines.
      'revision': snapshot.generatedAt.microsecondsSinceEpoch,
    };
    final saved = await HomeWidget.saveWidgetData<String>(
      candidateKey,
      jsonEncode(candidate),
    );
    if (saved != true) throw StateError('Widget candidate could not be saved');
    for (final provider in providers) {
      await HomeWidget.updateWidget(qualifiedAndroidName: provider);
    }
  }
}
