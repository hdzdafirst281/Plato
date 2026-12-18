import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../../i18n/strings.g.dart';
import '../../auth/domain/repositories/auth_repository.dart';
import '../../workout/data/repositories/workout_repository.dart';
import '../data/home_widget_gateway.dart';
import '../domain/widget_snapshot.dart';
import 'widget_snapshot_reader.dart';

class HomeWidgetCoordinator with WidgetsBindingObserver {
  static HomeWidgetCoordinator? instance;
  final SharedPreferences prefs;
  final AuthRepository auth;
  final WorkoutRepository workouts;
  final HomeWidgetGateway gateway;
  final DateTime Function() clock;
  final bool enabled;
  final Stream<String?>? accountChanges;
  final Stream<Object?>? historyChanges;
  final Future<WidgetSnapshot> Function() load;
  final _subscriptions = <StreamSubscription<dynamic>>[];
  StreamSubscription<dynamic>? _history;
  Timer? _debounce;
  Future<void> _work = Future.value();
  int _revision = 0;
  bool _disposed = false;
  String? _locale;

  HomeWidgetCoordinator({
    required this.prefs,
    required this.auth,
    required this.workouts,
    HomeWidgetGateway? gateway,
    DateTime Function()? clock,
    bool? enabled,
    this.accountChanges,
    this.historyChanges,
    Future<WidgetSnapshot> Function()? load,
  }) : gateway = gateway ?? HomeWidgetGateway(),
       clock = clock ?? DateTime.now,
       enabled = enabled ?? Platform.isAndroid,
       load =
           load ??
           WidgetSnapshotReader(
             auth: auth,
             workouts: workouts,
             prefs: prefs,
             clock: clock,
           ).read;

  Future<void> initialize() async {
    if (!enabled) return;
    instance = this;
    HomeWidgetBridge.initialize();
    WidgetsBinding.instance.addObserver(this);
    await prefs.reload();
    if (!prefs.containsKey('app_lang')) {
      await prefs.setString(
        'app_lang',
        LocaleSettings.currentLocale.languageCode == 'vi' ? 'vi' : 'en',
      );
    }
    // A killed wipe may have cleared only some tables. Keep its widget neutral
    // until a subsequent wipe completes; ordinary auth transitions can resume.
    if (prefs.getBool('home_widget_wipe_pending') == true)
      await prefs.setBool('home_widget_reset_failed', true);
    if (prefs.getBool('home_widget_reset_failed') != true)
      await prefs.remove('home_widget_resetting');
    await _ensureContext();
    _subscriptions.add(
      auth.profileUpdateStream.listen((_) => requestRefresh()),
    );
    _subscriptions.add(
      LocaleSettings.getLocaleStream().listen((_) => requestRefresh()),
    );
    if (accountChanges != null) {
      var previousUser = auth.currentUserId?.trim();
      _subscriptions.add(
        accountChanges!.listen((user) {
          final nextUser = user?.trim();
          // Initial-session/token events for the same owner must not discard boot reads.
          if (nextUser == previousUser) return;
          previousUser = nextUser;
          requestRefresh();
        }),
      );
    }
    _subscriptions.add(
      HomeWidgetBridge.events.stream
          .where((e) => e.method == 'widgetsChanged')
          .listen((_) => requestRefresh()),
    );
    HomeWidgetBridge.foregroundRefresh = refreshNow;
    await refreshNow();
  }

  Future<void> _ensureContext() async {
    final user = auth.currentUserId?.trim();
    final previous = prefs.getString('home_widget_scope');
    final scope = user != null && user.isNotEmpty
        ? 'user_$user'
        : previous?.startsWith('guest_') == true
        ? previous!
        : 'guest_${const Uuid().v4()}';
    final locale = prefs.getString('app_lang') == 'vi' ? 'vi' : 'en';
    if (scope != previous) {
      await prefs.setInt(
        'home_widget_generation',
        (prefs.getInt('home_widget_generation') ?? 0) + 1,
      );
      await prefs.setString('home_widget_scope', scope);
    }
    if (scope != previous || _locale != locale) {
      _locale = locale;
      await gateway.contextChanged();
    }
  }

  void requestRefresh() {
    if (!enabled || _disposed) return;
    _revision++;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), () {
      unawaited(
        refreshNow().catchError((Object error) {
          debugPrint('Widget refresh failed: ${error.runtimeType}');
        }),
      );
    });
  }

  Future<void> refreshNow() {
    if (!enabled || _disposed) return Future.value();
    final revision = ++_revision;
    final task = _work.then((_) async {
      await prefs.reload();
      if (_disposed ||
          prefs.getBool('home_widget_resetting') == true ||
          prefs.getBool('home_widget_reset_failed') == true)
        return;
      await _ensureContext();
      final installed = await gateway.hasWidgets();
      if (installed && _history == null) {
        // A table invalidation is sufficient here. The reader performs the
        // actual history query once, after bursts have been coalesced.
        _history = (historyChanges ?? workouts.workoutHistoryStream).listen(
          (_) => requestRefresh(),
          onError: (Object error) =>
              debugPrint('Widget history stream failed: ${error.runtimeType}'),
        );
      } else if (!installed) {
        await _history?.cancel();
        _history = null;
      }
      if (!installed || revision != _revision) return;
      final snapshot = await load();
      await prefs.reload();
      if (_disposed ||
          revision != _revision ||
          prefs.getBool('home_widget_resetting') == true ||
          !snapshot.isCurrentFor(
            scope: prefs.getString('home_widget_scope') ?? '',
            generation: prefs.getInt('home_widget_generation') ?? 0,
            now: clock(),
            locale: prefs.getString('app_lang') == 'vi' ? 'vi' : 'en',
          ))
        return;
      await gateway.publish(snapshot);
    });
    _work = task.catchError((Object error) {
      debugPrint('Widget refresh failed: ${error.runtimeType}');
    });
    return task;
  }

  Future<void> beginAccountTransition({bool wipe = false}) async {
    if (!enabled) return;
    _revision++;
    _debounce?.cancel();
    await prefs.setBool('home_widget_resetting', true);
    if (wipe) {
      await prefs.setBool('home_widget_wipe_pending', true);
      await prefs.remove('home_widget_reset_failed');
    }
    await prefs.setInt(
      'home_widget_generation',
      (prefs.getInt('home_widget_generation') ?? 0) + 1,
    );
    if (wipe)
      await prefs.setString('home_widget_scope', 'guest_${const Uuid().v4()}');
    // Native invalidates both displayed snapshots before any caller wipes account data.
    await gateway.contextChanged();
  }

  Future<void> endAccountTransition() async {
    if (!enabled) return;
    await _ensureContext();
    if (prefs.getBool('home_widget_wipe_pending') == true)
      await markResetFailed();
    if (prefs.getBool('home_widget_reset_failed') == true) {
      await gateway.contextChanged();
      return;
    }
    await prefs.remove('home_widget_resetting');
    await gateway.contextChanged();
    await refreshNow();
  }

  Future<void> markResetFailed() async {
    await prefs.setBool('home_widget_reset_failed', true);
    await prefs.setBool('home_widget_resetting', true);
    await gateway.contextChanged();
  }

  Future<void> completeLocalWipe() async {
    await prefs.remove('home_widget_wipe_pending');
  }

  static Future<T> withAccountTransition<T>(Future<T> Function() action) async {
    final coordinator = instance;
    await coordinator?.beginAccountTransition();
    try {
      return await action();
    } finally {
      await coordinator?.endAccountTransition();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) requestRefresh();
  }

  Future<void> dispose() async {
    _disposed = true;
    _revision++;
    _debounce?.cancel();
    await _history?.cancel();
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    WidgetsBinding.instance.removeObserver(this);
    if (instance == this) {
      instance = null;
      HomeWidgetBridge.foregroundRefresh = null;
    }
  }
}
