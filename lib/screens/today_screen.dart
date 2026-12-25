import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../models/run.dart';
import '../tracking/run_controller.dart';
import '../training/stats.dart';
import '../widgets/open_screen.dart';
import '../widgets/workout_tile.dart';
import 'exercises_screen.dart';
import 'plan_setup_screen.dart';
import 'run_detail_screen.dart';
import 'run_screen.dart';
import 'settings_screen.dart';
import 'workout_screen.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final controller = context.watch<RunController>();
    final today = dateOnly(DateTime.now());
    final recovered = app.recovered;

    return Scaffold(
      appBar: AppBar(
        title: Text(formatDate(today)),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () => openScreen(context, const SettingsScreen()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (recovered != null) _Recovered(run: recovered),
          if (controller.active)
            _RunInProgress(controller: controller)
          else
            FilledButton.icon(
              style: goButtonStyle(),
              onPressed: () => openScreen(context, const RunScreen()),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start free run'),
            ),
          const SizedBox(height: 24),
          ..._training(context, app, today),
          const SizedBox(height: 24),
          _ThisWeek(app: app, today: today),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.fitness_center),
            title: const Text('Exercises'),
            subtitle: const Text('Warm-up, stretching, leg and core routines.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => openScreen(context, const ExercisesScreen()),
          ),
          if (!app.signedIn)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cloud_off),
              title: const Text('Back up your runs'),
              subtitle: const Text('Sign in so a lost phone does not lose your training.'),
              onTap: () => openScreen(context, const SettingsScreen()),
            ),
        ],
      ),
    );
  }

  List<Widget> _training(BuildContext context, AppState app, DateTime today) {
    final plan = app.plan;
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        );
    Widget tile(Workout workout, {bool showDate = false}) => WorkoutTile(
          workout: workout,
          showDate: showDate,
          onTap: () => openScreen(context, WorkoutScreen(workoutId: workout.id)),
        );
    Widget createPlan() => FilledButton(
          onPressed: () => openScreen(context, const PlanSetupScreen()),
          child: const Text('Create plan'),
        );

    if (plan == null) {
      return [
        heading('No training plan yet'),
        const Text('Say what you are training for and get a week by week plan.'),
        const SizedBox(height: 12),
        createPlan(),
      ];
    }
    if (today.isAfter(plan.raceDate)) {
      return [
        heading('Plan finished'),
        const Text('Recover well, then set your next goal.'),
        const SizedBox(height: 12),
        createPlan(),
      ];
    }

    final todays = plan.workoutsOn(today);
    final tomorrow = addDays(today, 1);
    final tomorrows = plan.workoutsOn(tomorrow);
    final next = tomorrows.isEmpty ? plan.nextWorkoutAfter(tomorrow) : null;
    return [
      if (todays.isNotEmpty) ...[
        heading('Today'),
        for (final workout in todays) tile(workout),
      ] else ...[
        heading(today.isBefore(plan.startDate) ? 'Your plan starts soon' : 'Rest day'),
        const Text('Nothing planned today.'),
      ],
      if (!tomorrow.isBefore(plan.startDate) && !tomorrow.isAfter(plan.raceDate)) ...[
        const SizedBox(height: 16),
        heading('Tomorrow'),
        if (tomorrows.isEmpty) const Text('Rest day.'),
        for (final workout in tomorrows) tile(workout),
      ],
      if (next != null) ...[
        const SizedBox(height: 16),
        heading('Next up'),
        tile(next, showDate: true),
      ],
    ];
  }
}

class _Recovered extends StatelessWidget {
  const _Recovered({required this.run});

  final Run run;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('A run of ${formatKm(run.distanceM)} km was not saved. It is now in Activity.'),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: app.dismissRecovered, child: const Text('OK')),
                FilledButton(
                  onPressed: () {
                    openScreen(context, RunDetailScreen(runId: run.id));
                    app.dismissRecovered();
                  },
                  child: const Text('View run'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RunInProgress extends StatelessWidget {
  const _RunInProgress({required this.controller});

  final RunController controller;

  @override
  Widget build(BuildContext context) {
    final tracker = controller.tracker;
    return Card(
      color: trackBlue,
      child: ListTile(
        textColor: Colors.white,
        iconColor: Colors.white,
        leading: const Icon(Icons.directions_run),
        title: Text(controller.status == RunStatus.paused ? 'Run paused' : 'Run in progress'),
        subtitle: tracker == null
            ? null
            : Text('${formatKm(tracker.distanceM)} km in ${formatDuration(tracker.movingMs)}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openScreen(context, const RunScreen()),
      ),
    );
  }
}

class _ThisWeek extends StatelessWidget {
  const _ThisWeek({required this.app, required this.today});

  final AppState app;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final week = app.plan?.weekContaining(today);
    final start = week?.start ?? weekStartOf(today);
    final done = kmBetween(app.runs, start, addDays(start, 7));
    final planned = week?.plannedKm ?? 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('This week', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(
          planned > 0
              ? '${done.toStringAsFixed(1)} of ${planned.toStringAsFixed(0)} km'
              : '${done.toStringAsFixed(1)} km',
          style: numerals(32),
        ),
        if (planned > 0) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: math.min(1.0, done / planned), minHeight: 8),
        ],
      ],
    );
  }
}
