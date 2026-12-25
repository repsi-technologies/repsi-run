import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config.dart';
import 'data/app_state.dart';
import 'data/local_store.dart';
import 'data/sync_service.dart';
import 'strava/strava_service.dart';
import 'tracking/run_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  } catch (_) {
    // Backup is optional. Recording a run must work without it.
  }
  final directory = await getApplicationDocumentsDirectory();
  final appState = AppState(LocalStore(directory), SyncService());
  await appState.load();
  final strava = StravaService(appState);
  await strava.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: appState),
        ChangeNotifierProvider<StravaService>.value(value: strava),
        ChangeNotifierProvider<RunController>(create: (_) => RunController(appState)),
      ],
      child: const RepsiApp(),
    ),
  );

  strava.start();
  unawaited(appState.syncNow());
}
