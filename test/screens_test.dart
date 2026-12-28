import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:provider/provider.dart';
import 'package:repsi_run/core/format.dart';
import 'package:repsi_run/core/theme.dart';
import 'package:repsi_run/data/app_state.dart';
import 'package:repsi_run/data/local_store.dart';
import 'package:repsi_run/data/sync_service.dart';
import 'package:repsi_run/models/plan.dart';
import 'package:repsi_run/models/run.dart';
import 'package:repsi_run/screens/exercises_screen.dart';
import 'package:repsi_run/screens/history_screen.dart';
import 'package:repsi_run/screens/home_shell.dart';
import 'package:repsi_run/screens/plan_screen.dart';
import 'package:repsi_run/screens/plan_setup_screen.dart';
import 'package:repsi_run/screens/progress_screen.dart';
import 'package:repsi_run/screens/run_detail_screen.dart';
import 'package:repsi_run/screens/run_screen.dart';
import 'package:repsi_run/screens/settings_screen.dart';
import 'package:repsi_run/screens/strength_screen.dart';
import 'package:repsi_run/screens/workout_screen.dart';
import 'package:repsi_run/strava/strava_service.dart';
import 'package:repsi_run/tracking/location_source.dart';
import 'package:repsi_run/tracking/run_controller.dart';
import 'package:repsi_run/tracking/run_tracker.dart';
import 'package:repsi_run/tracking/voice_coach.dart';
import 'package:repsi_run/training/plan_generator.dart';

class _NoGps extends LocationSource {
  @override
  Future<LocationProblem?> prepare() async => null;

  @override
  Stream<GpsFix> fixes({bool direct = false}) => const Stream.empty();
}

class _Silent extends VoiceCoach {
  @override
  Future<void> init() async {}

  @override
  Future<void> say(String text) async {}
}

double _contrast(Color a, Color b) {
  final light = [a.computeLuminance(), b.computeLuminance()];
  return (light.reduce(math.max) + 0.05) / (light.reduce(math.min) + 0.05);
}

void main() {
  final today = dateOnly(DateTime.now());
  final plan = generatePlan(PlanRequest(
    goal: GoalDistance.half,
    startDate: addDays(today, -21),
    daysPerWeek: 4,
    longRunWeekday: DateTime.sunday,
    current5kTimeS: 28 * 60,
    currentWeeklyKm: 25,
  ));
  final run = Run(
    id: 'run',
    startedAt: today.toUtc(),
    movingMs: 3 * 3600 * 1000 + 25 * 60 * 1000,
    elapsedMs: 3 * 3600 * 1000 + 30 * 60 * 1000,
    distanceM: 30120,
    elevationGainM: 412,
    calories: 2140,
    type: RunType.long,
    title: 'Morning run around the lake and back',
    updatedAt: today.toUtc(),
    effort: 7,
    notes: 'Felt good.',
    splits: const [
      Split(km: 1, distanceM: 1000, durationMs: 400000),
      Split(km: 2, distanceM: 1000, durationMs: 420000),
    ],
    bestEffortsMs: const {'1k': 380000, '5k': 1980000, '10k': 4100000},
  );

  setUpAll(() async {
    // Real fonts, so that text takes the space it takes on a phone.
    for (final (family, files) in [
      ('Figtree', ['Figtree-Regular', 'Figtree-SemiBold', 'Figtree-Bold']),
      ('Gabarito', ['Gabarito-Bold']),
    ]) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
      }
      await loader.load();
    }
  });

  Future<void> show(
    WidgetTester tester,
    Widget screen, {
    required Brightness brightness,
    required Size size,
    required double textScale,
    bool empty = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppState(LocalStore(Directory.systemTemp), SyncService());
    if (!empty) {
      app.plan = plan;
      app.runs = [run];
    }
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AppState>.value(value: app),
        ChangeNotifierProvider<StravaService>(create: (_) => StravaService(app)),
        ChangeNotifierProvider<RunController>(
          create: (_) => RunController(app, location: _NoGps(), voice: _Silent()),
        ),
      ],
      child: MaterialApp(
        theme: buildTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen,
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    // Lists build what is on screen only, so go through all of it.
    final lists = find.byType(Scrollable).hitTestable();
    for (var i = 0; i < 12 && lists.evaluate().isNotEmpty; i++) {
      await tester.drag(lists.first, const Offset(0, -400), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  final strength = plan.allWorkouts.firstWhere((w) => !w.isRun, orElse: () => plan.allWorkouts.first);
  final intervals = plan.allWorkouts.firstWhere((w) => w.steps.length > 1);
  final screens = <String, Widget Function()>{
    'today': () => const HomeShell(),
    'plan': () => const PlanScreen(),
    'activity': () => const HistoryScreen(),
    'progress': () => const ProgressScreen(),
    'run detail': () => const RunDetailScreen(runId: 'run'),
    'settings': () => const SettingsScreen(),
    'plan questions': () => const PlanSetupScreen(),
    'exercises': () => const ExercisesScreen(),
    'strength': () => const StrengthScreen(routineId: 'legs-a'),
    'strength workout': () => WorkoutScreen(workoutId: strength.id),
    'run workout': () => WorkoutScreen(workoutId: intervals.id),
    'before a run': () => const RunScreen(),
  };
  for (final MapEntry(key: name, value: build) in screens.entries) {
    testWidgets('$name fits a phone in light and dark', (tester) async {
      await show(tester, build(),
          brightness: Brightness.light, size: const Size(384, 640), textScale: 1);
      await show(tester, build(),
          brightness: Brightness.dark, size: const Size(384, 640), textScale: 1);
    });
    testWidgets('$name fits a small phone with large text', (tester) async {
      await show(tester, build(),
          brightness: Brightness.light, size: const Size(320, 568), textScale: 1.3);
    });
  }
  testWidgets('the tabs work before there is a plan or a run', (tester) async {
    for (final screen in const [HomeShell(), PlanScreen(), HistoryScreen(), ProgressScreen()]) {
      await show(tester, screen,
          brightness: Brightness.light,
          size: const Size(320, 568),
          textScale: 1.3,
          empty: true);
    }
  });

  test('text is readable on every colour it sits on', () {
    for (final brightness in Brightness.values) {
      final c = buildTheme(brightness).colorScheme;
      final pairs = {
        'text on page': (c.onSurface, c.surface),
        'text on card': (c.onSurface, c.surfaceContainerLow),
        'quiet text on page': (c.onSurfaceVariant, c.surface),
        'quiet text on card': (c.onSurfaceVariant, c.surfaceContainerLow),
        'primary': (c.onPrimary, c.primary),
        'primary container': (c.onPrimaryContainer, c.primaryContainer),
        'secondary': (c.onSecondary, c.secondary),
        'secondary container': (c.onSecondaryContainer, c.secondaryContainer),
        'orange text on card': (c.tertiary, c.surfaceContainerLow),
        'error on card': (c.error, c.surfaceContainerLow),
        'go button': (ink, accent),
        'panel': (Colors.white, panel),
      };
      pairs.forEach((name, pair) {
        expect(_contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5), reason: '$name, $brightness');
      });
    }
  });
}
