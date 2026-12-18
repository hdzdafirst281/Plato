import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/di/injection.dart';
import '../../../core/navigation/app_router.dart';
import '../../auth/presentation/bloc/auth_cubit.dart';
import '../../workout/presentation/bloc/active_session_cubit.dart';
import '../../workout/presentation/components/workout_components.dart';
import '../application/home_widget_launch_handler.dart';
import '../data/home_widget_gateway.dart';

/// Mounted in the main shell, so a widget never bypasses splash/onboarding.
class HomeWidgetLaunchHost extends StatefulWidget {
  final Widget child;
  const HomeWidgetLaunchHost({super.key, required this.child});
  @override
  State<HomeWidgetLaunchHost> createState() => _HomeWidgetLaunchHostState();
}

class _HomeWidgetLaunchHostState extends State<HomeWidgetLaunchHost>
    with WidgetsBindingObserver {
  final _handler = HomeWidgetLaunchHandler();
  StreamSubscription<dynamic>? _events;
  Timer? _retry;
  bool _draftReady = false;
  bool _scheduled = false;
  bool _foreground = true;
  String? _readinessLog;

  @override
  void initState() {
    super.initState();
    if (!Platform.isAndroid) return;
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _handler.addListener(_schedule);
    HomeWidgetBridge.initialize();
    _events = HomeWidgetBridge.events.stream
        .where((e) => e.method == 'launch')
        .listen((e) => _receive(e.arguments));
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await context.read<ActiveSessionCubit>().draftReady;
    if (!mounted) return;
    _draftReady = true;
    try {
      _receive(
        await HomeWidgetBridge.channel.invokeMethod<Object?>(
          'getPendingLaunch',
        ),
      );
    } catch (error) {
      debugPrint('Widget launch bridge unavailable: ${error.runtimeType}');
    }
    _schedule();
  }

  void _receive(Object? data) {
    if (!mounted) return;
    final request = HomeWidgetLaunch.parse(data);
    if (request == null) return;
    if (kDebugMode)
      debugPrint('Widget launch received: ${request.action.name}');
    _handler.accept(request);
    unawaited(
      HomeWidgetBridge.channel.invokeMethod<void>('acknowledgeLaunch', {
        'nonce': request.nonce,
      }),
    );
  }

  void _schedule() {
    if (!mounted || _scheduled || !_handler.hasPending) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _scheduled = false;
      if (!mounted) return;
      final prefs = getIt<SharedPreferences>();
      final route = AppRouter.router.routeInformationProvider.value.uri.path;
      final ready =
          _foreground &&
          _draftReady &&
          prefs.getBool('isFirstRun') == false &&
          prefs.getBool('home_widget_resetting') != true &&
          !context.read<AuthCubit>().state.isLoading &&
          !AppRouter.isTourActive.value &&
          (ModalRoute.of(context)?.isCurrent ?? true) &&
          route != '/' &&
          !route.contains('onboarding') &&
          !route.contains('auth_otp') &&
          !route.contains('workout_rewards');
      if (kDebugMode) {
        final status =
            'foreground=$_foreground draft=$_draftReady setup=${prefs.getBool('isFirstRun') == false} '
            'reset=${prefs.getBool('home_widget_resetting')} auth=${context.read<AuthCubit>().state.isLoading} '
            'tour=${AppRouter.isTourActive.value} modal=${ModalRoute.of(context)?.isCurrent} route=$route';
        if (_readinessLog != status) {
          _readinessLog = status;
          debugPrint('Widget launch readiness: $status');
        }
      }
      try {
        await _handler.drain(
          ready: ready,
          scope: prefs.getString('home_widget_scope') ?? '',
          generation: prefs.getInt('home_widget_generation') ?? 0,
          execute: _execute,
        );
      } catch (error) {
        debugPrint('Widget launch failed: ${error.runtimeType}');
      }
      if (mounted && _handler.hasPending) {
        _retry?.cancel();
        _retry = Timer(const Duration(milliseconds: 250), _schedule);
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _execute(HomeWidgetAction action) async {
    final prefs = getIt<SharedPreferences>();
    final scope = prefs.getString('home_widget_scope');
    final generation = prefs.getInt('home_widget_generation');
    AppRouter.expandWorkoutScreenNotifier.value = false;
    AppRouter.router.go('/workout');
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || action == HomeWidgetAction.openWorkout) return;
    final active = context.read<ActiveSessionCubit>();
    await handleStartWorkoutConflict(
      context: context,
      activeSessionCubit: active,
      onConfirmStart: () {
        if (!mounted ||
            prefs.getBool('home_widget_resetting') == true ||
            scope != prefs.getString('home_widget_scope') ||
            generation != prefs.getInt('home_widget_generation'))
          return;
        active.startNewEmptyWorkout();
        AppRouter.expandWorkoutScreenNotifier.value = true;
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _schedule();
  }

  @override
  void dispose() {
    _retry?.cancel();
    _events?.cancel();
    _handler.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
