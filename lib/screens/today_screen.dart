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
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 280,
            backgroundColor: ink,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            centerTitle: false,
            title: const RepsiLogo(height: 34, onDark: true),
            actions: [
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings),
                onPressed: () => openScreen(context, const SettingsScreen()),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _Hero(date: formatDate(today), headline: _headline(app.plan, today)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(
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
                const SizedBox(height: 20),
                ..._training(context, app, today),
                const SizedBox(height: 24),
                _ThisWeek(app: app, today: today),
                const SizedBox(height: 24),
                _ExercisesBanner(onTap: () => openScreen(context, const ExercisesScreen())),
                if (!app.signedIn)
                  ListTile(
                    contentPadding: const EdgeInsets.only(top: 8),
                    leading: const Icon(Icons.cloud_off),
                    title: const Text('Back up your runs'),
                    subtitle: const Text('Sign in so a lost phone does not lose your training.'),
                    onTap: () => openScreen(context, const SettingsScreen()),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What today is about, shown over the photo.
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

class _Hero extends StatelessWidget {
  const _Hero({required this.date, required this.headline});

  final String date;
  final String headline;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/photos/group-run.jpg',
          fit: BoxFit.cover,
          alignment: const Alignment(-0.35, 0),
          excludeFromSemantics: true,
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xCC141414), Color(0x4D141414), Color(0xF2141414)],
              stops: [0, 0.45, 0.95],
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(date, style: const TextStyle(color: Colors.white)),
              Text(
                headline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ExercisesBanner extends StatelessWidget {
  const _ExercisesBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: ink,
      child: Ink.image(
        image: const AssetImage('assets/photos/stretch.jpg'),
        height: 150,
        fit: BoxFit.cover,
        colorFilter: const ColorFilter.mode(Color(0x73141414), BlendMode.srcATop),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Exercises',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
                ),
                const Text(
                  'Warm-up, stretching, leg and core routines.',
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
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
      color: ink,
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
              Slash(
                height: 26,
                fill: ran ? accent : due ? null : colors.onSurface.withValues(alpha: 0.12),
                border: due && !ran ? accent : null,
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('This week', style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          planned > 0
              ? '${done.toStringAsFixed(1)} of ${planned.toStringAsFixed(0)} km'
              : '${done.toStringAsFixed(1)} km',
          style: numerals(40),
        ),
        const SizedBox(height: 12),
        Row(children: [for (var i = 0; i < 7; i++) day(addDays(start, i))]),
      ],
    );
  }
}
