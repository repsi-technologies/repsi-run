import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../models/run.dart';
import '../tracking/run_controller.dart';
import '../training/stats.dart';
import '../widgets/brand.dart';
import '../widgets/open_screen.dart';
import '../widgets/track.dart';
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
        title: const RepsiLogo(height: 34),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => openScreen(context, const SettingsScreen()),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (recovered != null) _Recovered(run: recovered),
          _TodayPanel(
            date: formatDate(today),
            headline: _headline(app.plan, today),
            action: controller.active
                ? _RunInProgress(controller: controller)
                : FilledButton.icon(
                    style: goButtonStyle(),
                    onPressed: () => openScreen(context, const RunScreen()),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Start free run'),
                  ),
          ),
          const SizedBox(height: 20),
          ..._training(context, app, today),
          const SizedBox(height: 16),
          _ThisWeek(app: app, today: today),
          const SizedBox(height: 16),
          _ExercisesCard(onTap: () => openScreen(context, const ExercisesScreen())),
          if (!app.signedIn) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                leading: const Icon(Icons.cloud_off),
                title: const Text('Back up your runs'),
                subtitle: const Text('Sign in so a lost phone does not lose your training.'),
                onTap: () => openScreen(context, const SettingsScreen()),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// What today is about.
  String _headline(TrainingPlan? plan, DateTime today) {
    if (plan == null) return 'What are you training for?';
    if (today.isAfter(plan.raceDate)) return 'Plan finished';
    if (today.isBefore(plan.startDate)) return 'Your plan starts ${formatDate(plan.startDate)}';
    final workouts = plan.workoutsOn(today);
    return workouts.isEmpty ? 'Rest day' : workouts.first.title;
  }

  List<Widget> _training(BuildContext context, AppState app, DateTime today) {
    final plan = app.plan;
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: Theme.of(context).textTheme.titleLarge),
        );
    Widget tile(Workout workout, {bool showDate = false}) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: WorkoutTile(
            workout: workout,
            showDate: showDate,
            onTap: () => openScreen(context, WorkoutScreen(workoutId: workout.id)),
          ),
        );
    Widget createPlan() => FilledButton(
          onPressed: () => openScreen(context, const PlanSetupScreen()),
          child: const Text('Create plan'),
        );

    if (plan == null) {
      return [
        const Text('Pick a distance, from 5K to ultra, and get a week by week plan.'),
        const SizedBox(height: 12),
        createPlan(),
      ];
    }
    if (today.isAfter(plan.raceDate)) {
      return [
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
        const SizedBox(height: 12),
      ],
      if (!tomorrow.isBefore(plan.startDate) && !tomorrow.isAfter(plan.raceDate)) ...[
        heading('Tomorrow'),
        if (tomorrows.isEmpty) const Text('Rest day.'),
        for (final workout in tomorrows) tile(workout),
        const SizedBox(height: 12),
      ],
      if (next != null) ...[
        heading('Next up'),
        tile(next, showDate: true),
      ],
    ];
  }
}

/// What today is about, and the button to go.
class _TodayPanel extends StatelessWidget {
  const _TodayPanel({required this.date, required this.headline, required this.action});

  final String date;
  final String headline;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset(
            'assets/photos/group-run.jpg',
            height: 136,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.3),
            excludeFromSemantics: true,
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(date, style: const TextStyle(color: Colors.white)),
                Text(
                  headline,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 16),
                action,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExercisesCard extends StatelessWidget {
  const _ExercisesCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Image.asset(
              'assets/photos/stretch.jpg',
              height: 120,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Exercises', style: Theme.of(context).textTheme.titleLarge),
                        const Text('Warm-up, stretching, leg and core routines.'),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Recovered extends StatelessWidget {
  const _Recovered({required this.run});

  final Run run;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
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
      color: const Color(0x26FFFFFF),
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
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    Widget day(DateTime date) {
      final ran = app.runs.any((r) => isSameDay(r.startedAt.toLocal(), date));
      final due = app.plan?.workoutsOn(date).any((w) => w.isRun) ?? false;
      final name = weekdayNames[date.weekday - 1];
      return Expanded(
        child: Semantics(
          label: '$name, ${ran ? 'ran' : due ? 'run planned' : 'no run'}',
          excludeSemantics: true,
          child: Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ran
                      ? colors.primary
                      : due
                          ? null
                          : colors.surfaceContainerHighest,
                  border: due && !ran ? Border.all(color: colors.primary, width: 2) : null,
                ),
                child: ran ? Icon(Icons.check, size: 18, color: colors.onPrimary) : null,
              ),
              const SizedBox(height: 4),
              Text(
                name,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: isSameDay(date, today) ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('This week', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              children: [
                if (planned > 0) ...[
                  Track(progress: done / planned, lane: colors.surfaceContainerHighest),
                  const SizedBox(width: 16),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('${done.toStringAsFixed(1)} km', style: numerals(36)),
                      ),
                      if (planned > 0) Text('of ${planned.toStringAsFixed(0)} km planned'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(children: [for (var i = 0; i < 7; i++) day(addDays(start, i))]),
          ],
        ),
      ),
    );
  }
}
