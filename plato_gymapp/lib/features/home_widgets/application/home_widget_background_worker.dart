import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/database/app_database.dart';
import '../../auth/data/repositories/auth_repository_impl.dart';
import '../../workout/data/repositories/workout_repository.dart';
import '../data/home_widget_gateway.dart';
import '../domain/widget_snapshot.dart';
import 'widget_snapshot_reader.dart';

class HomeWidgetBackgroundWorker {
  static const taskName = 'vn.zenithas.plato.widget_refresh';
  static Future<bool> run() async {
    if (!Platform.isAndroid) return true;
    WidgetsFlutterBinding.ensureInitialized();
    final gateway = HomeWidgetGateway();
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (!prefs.containsKey('home_widget_scope') ||
        prefs.getBool('home_widget_resetting') == true ||
        prefs.getBool('home_widget_reset_failed') == true ||
        !await gateway.hasWidgets())
      return true;
    AppDatabase? db;
    SupabaseClient? client;
    AuthRepositoryImpl? auth;
    try {
      final scope = prefs.getString('home_widget_scope')!;
      final generation = prefs.getInt('home_widget_generation') ?? 0;
      final locale = prefs.getString('app_lang') == 'vi' ? 'vi' : 'en';
      WidgetSnapshot snapshot;
      if (prefs.getBool('isFirstRun') != false) {
        snapshot = WidgetSnapshot.neutral(
          scope: scope,
          generation: generation,
          now: DateTime.now(),
          locale: locale,
          state: WidgetSnapshotState.setupRequired,
        );
      } else {
        await dotenv.load(fileName: '.env');
        client = SupabaseClient(
          dotenv.env['SUPABASE_URL']!,
          dotenv.env['SUPABASE_ANON_KEY']!,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        auth = AuthRepositoryImpl(client, prefs);
        db = await AppDatabase.openWidgetReadOnlyConnection();
        snapshot = await WidgetSnapshotReader(
          auth: auth,
          workouts: WorkoutRepository(db, client),
          prefs: prefs,
        ).read();
      }
      await prefs.reload();
      if (prefs.getBool('home_widget_resetting') == true ||
          !snapshot.isCurrentFor(
            scope: prefs.getString('home_widget_scope') ?? '',
            generation: prefs.getInt('home_widget_generation') ?? 0,
            now: DateTime.now(),
            locale: prefs.getString('app_lang') == 'vi' ? 'vi' : 'en',
          ))
        return true;
      await gateway.publish(snapshot);
      await prefs.setInt(
        'home_widget_last_background_at',
        DateTime.now().millisecondsSinceEpoch,
      );
      debugPrint('Widget background refresh completed');
      return true;
    } catch (error) {
      debugPrint('Widget background refresh failed: ${error.runtimeType}');
      return false;
    } finally {
      auth?.dispose();
      await db?.close();
      await client?.dispose();
    }
  }
}
