import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../tracking/run_controller.dart';
import '../training/strength_library.dart';
import '../widgets/brand.dart';
import '../widgets/open_screen.dart';
import '../widgets/workout_tile.dart';
import 'run_detail_screen.dart';
import 'run_screen.dart';
import 'strength_screen.dart';

/// What one planned session involves, and the button to do it.
class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final running = context.select<RunController, bool>((c) => c.active);
    final workout = app.plan?.workoutById(workoutId);
    if (workout == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This workout is no longer in your plan.')),
      );
    }
    final routine = routines[workout.routineId];
    final before = routines[routineBefore(workout.type)];
    final after = routines[routineAfter(workout.type)];
    final runId = workout.runId;
    final hasRun = runId != null && app.runs.any((r) => r.id == runId);
    final totals = [
      if (workout.distanceKm > 0) 'about ${workout.distanceKm.toStringAsFixed(1)} km',
      if (workout.durationMin > 0) 'about ${workout.durationMin} min',
    ].join(', ');

    return Scaffold(
      appBar: AppBar(title: Text(workout.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${formatDate(workout.date)}, ${workout.type.label.toLowerCase()}'),
          if (totals.isNotEmpty) Text(totals),
          const SizedBox(height: 12),
          Text(workout.description, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 12),
          if (before != null) _RoutineTile(heading: 'Before', routine: before),
          for (final step in workout.steps)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(step.label),
              subtitle: stepPace(step) == null ? null : Text(stepPace(step)!),
              trailing: Text(stepLength(step), style: numerals(16)),
            ),
          if (after != null) _RoutineTile(heading: 'After', routine: after),
          if (routine != null)
            for (final exercise in routine.exercises) _ExerciseRow(exercise: exercise),
          const SizedBox(height: 16),
          if (!workout.done)
            FilledButton(
              style: goButtonStyle(),
              onPressed: () => openScreen(
                context,
                workout.isRun
                    ? RunScreen(workout: workout)
                    : StrengthScreen(routineId: workout.routineId ?? 'legs-a', workoutId: workout.id),
              ),
              child: Text(
                !workout.isRun
                    ? 'Start strength session'
                    : running
                        ? 'Open the run in progress'
                        : 'Start workout',
              ),
            ),
          if (runId != null && hasRun)
            OutlinedButton(
              onPressed: () => openScreen(context, RunDetailScreen(runId: runId)),
              child: const Text('View the run'),
            ),
          TextButton(
            onPressed: () => app.setWorkoutDone(workout.id, !workout.done),
            child: Text(workout.done ? 'Mark as not done' : 'Mark as done'),
          ),
        ],
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.exercise});

  final Exercise exercise;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: ClipRRect(
        borderRadius: tileRadius,
        child: ExerciseGif(name: exercise.name, width: 80),
      ),
      title: Text(exercise.name),
      subtitle: Text(exercise.cue),
      trailing: Text('${exercise.sets} x ${exercise.reps}'),
    );
  }
}

/// Exercises that belong with a run, folded away until needed.
class _RoutineTile extends StatelessWidget {
  const _RoutineTile({required this.heading, required this.routine});

  final String heading;
  final Routine routine;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      leading: const Icon(Icons.fitness_center),
      title: Text('$heading: ${routine.title.toLowerCase()}'),
      subtitle: Text(routine.about),
      children: [for (final exercise in routine.exercises) _ExerciseRow(exercise: exercise)],
    );
  }
}
