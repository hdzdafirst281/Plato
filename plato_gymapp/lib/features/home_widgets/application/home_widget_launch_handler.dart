import 'package:flutter/foundation.dart';

enum HomeWidgetAction { openWorkout, startEmptyWorkout }

class HomeWidgetLaunch {
  final HomeWidgetAction action;
  final String nonce;
  final String scope;
  final int generation;
  const HomeWidgetLaunch(this.action, this.nonce, this.scope, this.generation);

  static HomeWidgetLaunch? parse(Object? value) {
    if (value is! Map ||
        value['nonce'] is! String ||
        value['scope'] is! String ||
        value['generation'] is! int ||
        (value['generation'] as int) < 0)
      return null;
    final nonce = value['nonce'] as String;
    if (nonce.isEmpty || nonce.length > 100) return null;
    final action = switch (value['action']) {
      'openWorkout' => HomeWidgetAction.openWorkout,
      'startEmptyWorkout' => HomeWidgetAction.startEmptyWorkout,
      _ => null,
    };
    return action == null
        ? null
        : HomeWidgetLaunch(
            action,
            nonce,
            value['scope'] as String,
            value['generation'] as int,
          );
  }
}

/// Keeps one intent until shell/draft/dialog readiness; each native delivery has its own nonce.
class HomeWidgetLaunchHandler extends ChangeNotifier {
  final DateTime Function() clock;
  final _seen = <String>{};
  HomeWidgetLaunch? _pending;
  bool busy = false;
  bool _disposed = false;
  DateTime? _lastQuickCompleted;
  bool get hasPending => _pending != null;
  HomeWidgetLaunchHandler({DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  void accept(HomeWidgetLaunch request) {
    if (_disposed || !_seen.add(request.nonce)) return;
    if (_seen.length > 64) _seen.remove(_seen.first);
    if (busy ||
        (request.action == HomeWidgetAction.startEmptyWorkout &&
            _lastQuickCompleted != null &&
            clock().difference(_lastQuickCompleted!) <
                const Duration(milliseconds: 650)))
      return;
    _pending = request;
    notifyListeners();
  }

  Future<void> drain({
    required bool ready,
    required String scope,
    required int generation,
    required Future<void> Function(HomeWidgetAction action) execute,
  }) async {
    if (_disposed || busy || !ready || _pending == null) return;
    final request = _pending!;
    _pending = null;
    if (request.scope.isNotEmpty &&
        (request.scope != scope || request.generation != generation))
      return;
    busy = true;
    try {
      await execute(request.action);
    } finally {
      if (request.action == HomeWidgetAction.startEmptyWorkout)
        _lastQuickCompleted = clock();
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
