import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/plan.dart';

IconData workoutIcon(WorkoutType type) => switch (type) {
      WorkoutType.easy => Icons.directions_run,
      WorkoutType.long => Icons.route,
      WorkoutType.tempo => Icons.speed,
      WorkoutType.intervals => Icons.timer,
      WorkoutType.runWalk => Icons.directions_walk,
      WorkoutType.strength => Icons.fitness_center,
      WorkoutType.race => Icons.flag,
    };

/// How long a step lasts, as a distance or a time.
String stepLength(WorkoutStep step) {
  final meters = step.distanceM;
  if (meters == null) return formatDuration((step.durationS ?? 0) * 1000);
  if (meters < 1000) return '${meters.round()} m';
  return '${formatKm(meters, decimals: meters % 1000 == 0 ? 0 : 2)} km';
}

/// The target pace range of a step, if it has one.
String? stepPace(WorkoutStep step) {
  if (step.paceFastS == null || step.paceSlowS == null) return null;
  return '${formatPace(step.paceFastS)} to ${formatPace(step.paceSlowS)} per km';
}

/// One planned session in a list.
class WorkoutTile extends StatelessWidget {
  const WorkoutTile({super.key, required this.workout, required this.onTap, this.showDate = true});

  final Workout workout;
  final VoidCallback onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (showDate) formatDate(workout.date),
      if (workout.distanceKm > 0) '${workout.distanceKm.toStringAsFixed(1)} km',
      if (workout.durationMin > 0) '${workout.durationMin} min',
    ].join(', ');
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: workout.done
              ? colors.primary
              : workout.type == WorkoutType.race
                  ? colors.secondaryContainer
                  : colors.primaryContainer,
          borderRadius: tileRadius,
        ),
        child: Icon(
          workout.done ? Icons.check : workoutIcon(workout.type),
          color: workout.done ? colors.onPrimary : colors.onPrimaryContainer,
          semanticLabel: workout.done ? 'Done' : workout.type.label,
        ),
      ),
      title: Text(workout.title, style: Theme.of(context).textTheme.titleMedium),
      subtitle: details.isEmpty ? null : Text(details),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
