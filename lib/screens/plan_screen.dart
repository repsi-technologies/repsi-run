import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../widgets/open_screen.dart';
import '../widgets/workout_tile.dart';
import 'plan_setup_screen.dart';
import 'workout_screen.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final plan = context.watch<AppState>().plan;
    void create() => openScreen(context, const PlanSetupScreen());

    return Scaffold(
      appBar: AppBar(
        title: const Text('Plan'),
        actions: [
          if (plan != null) TextButton(onPressed: create, child: const Text('New plan')),
        ],
      ),
      body: plan == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Pick a goal and how many days you can run. '
                      'You get every week up to race day.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: create, child: const Text('Create plan')),
                  ],
                ),
              ),
            )
          : _PlanList(plan: plan),
    );
  }
}

class _PlanList extends StatelessWidget {
  const _PlanList({required this.plan});

  final TrainingPlan plan;

  @override
  Widget build(BuildContext context) {
    final today = dateOnly(DateTime.now());
    final current = plan.weekContaining(today)?.number ??
        (today.isBefore(plan.startDate) ? 1 : null);
    final goalTime = plan.goalTimeS;

    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${plan.goal.label} plan', style: Theme.of(context).textTheme.headlineSmall),
              Text('Race day ${formatDate(plan.raceDate)}'),
              if (goalTime != null) Text('Goal time ${formatDuration(goalTime * 1000)}'),
              Text('${plan.weeks.length} weeks, ${plan.daysPerWeek} runs a week'),
            ],
          ),
        ),
        for (final note in plan.notes)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListTile(leading: const Icon(Icons.info_outline), title: Text(note)),
          ),
        for (final week in plan.weeks)
          ExpansionTile(
            key: PageStorageKey<String>('${plan.id}-${week.number}'),
            initiallyExpanded: week.number == current,
            title: Text('Week ${week.number}: ${week.phase}'),
            subtitle: Text(
              'From ${formatDate(week.start)}, ${week.plannedKm.round()} km, '
              '${week.workouts.where((w) => w.done).length} of ${week.workouts.length} done',
            ),
            children: [
              for (final workout in week.workouts)
                WorkoutTile(
                  workout: workout,
                  onTap: () => openScreen(context, WorkoutScreen(workoutId: workout.id)),
                ),
            ],
          ),
      ],
    );
  }
}
