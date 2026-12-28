import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../widgets/brand.dart';
import '../widgets/open_screen.dart';
import '../widgets/plan_calendar.dart';
import '../widgets/track.dart';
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
          ? EmptyState(
              text: 'Pick a goal and how many days you can run. '
                  'You get every week up to race day.',
              action: FilledButton(onPressed: create, child: const Text('Create plan')),
            )
          : _PlanView(key: ValueKey(plan.id), plan: plan),
    );
  }
}

class _PlanView extends StatefulWidget {
  const _PlanView({super.key, required this.plan});

  final TrainingPlan plan;

  @override
  State<_PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends State<_PlanView> {
  bool _calendar = true;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final today = dateOnly(DateTime.now());
    void open(Workout workout) => openScreen(context, WorkoutScreen(workoutId: workout.id));
    final current = plan.weekContaining(today)?.number ??
        (today.isBefore(plan.startDate) ? 1 : null);
    final goalTime = plan.goalTimeS;
    final daysLeft = daysBetween(today, plan.raceDate);

    return ListView(
      children: [
        Card(
          margin: const EdgeInsets.all(16),
          color: panel,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${plan.goalLabel} plan',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.white),
                  ),
                  Text('Race day ${formatDate(plan.raceDate)}'),
                  if (goalTime != null) Text('Goal time ${formatDuration(goalTime * 1000)}'),
                  Text('${plan.weeks.length} weeks, ${plan.daysPerWeek} runs a week'),
                  if (daysLeft > 0) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Track(
                          progress: daysBetween(plan.startDate, today) /
                              math.max(1, daysBetween(plan.startDate, plan.raceDate)),
                          lane: const Color(0x33FFFFFF),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('$daysLeft', style: numerals(44, color: Colors.white)),
                              Text(daysLeft == 1 ? 'day to go' : 'days to go'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Calendar')),
              ButtonSegment(value: false, label: Text('Weeks')),
            ],
            selected: {_calendar},
            onSelectionChanged: (value) => setState(() => _calendar = value.first),
          ),
        ),
        if (_calendar) PlanCalendar(plan: plan, today: today, onOpen: open),
        if (!_calendar)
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
                    onTap: () => open(workout),
                  ),
              ],
            ),
        const SizedBox(height: 16),
        for (final note in plan.notes)
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListTile(leading: const Icon(Icons.info_outline), title: Text(note)),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
