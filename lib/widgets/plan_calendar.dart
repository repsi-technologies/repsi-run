import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/plan.dart';
import 'workout_tile.dart';

/// The plan as a month. Tap a day to see its workouts.
class PlanCalendar extends StatefulWidget {
  const PlanCalendar({super.key, required this.plan, required this.today, required this.onOpen});

  final TrainingPlan plan;
  final DateTime today;
  final ValueChanged<Workout> onOpen;

  @override
  State<PlanCalendar> createState() => _PlanCalendarState();
}

class _PlanCalendarState extends State<PlanCalendar> {
  late DateTime _selected = widget.today;
  late DateTime _month = DateTime(widget.today.year, widget.today.month);

  void _moveMonth(int by) =>
      setState(() => _month = DateTime(_month.year, _month.month + by));

  String _dayTitle(DateTime day) {
    final date = formatDate(day);
    return switch (daysBetween(widget.today, day)) {
      0 => 'Today, $date',
      1 => 'Tomorrow, $date',
      _ => date,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byDay = <String, List<Workout>>{};
    for (final workout in widget.plan.allWorkouts) {
      byDay.putIfAbsent(dateKey(workout.date), () => []).add(workout);
    }
    final first = addDays(_month, 1 - _month.weekday);
    final lastDay = DateTime(_month.year, _month.month + 1, 0);
    final rows = (daysBetween(first, lastDay) + 7) ~/ 7;
    final chosen = widget.plan.workoutsOn(_selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous month',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: () => _moveMonth(-1),
                    ),
                    Expanded(
                      child: Text(
                        '${monthNames[_month.month - 1]} ${_month.year}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next month',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: () => _moveMonth(1),
                    ),
                  ],
                ),
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final name in weekdayNames)
                        Expanded(
                          child: Text(
                            name,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                for (var row = 0; row < rows; row++)
                  Row(
                    children: [
                      for (var column = 0; column < 7; column++)
                        Expanded(
                          child: _cell(theme, addDays(first, row * 7 + column), byDay),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Semantics(
            container: true,
            header: true,
            child: Text(_dayTitle(_selected), style: theme.textTheme.titleLarge),
          ),
        ),
        if (chosen.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text('Rest day. Nothing planned.'),
          ),
        for (final workout in chosen)
          WorkoutTile(
            workout: workout,
            showDate: false,
            onTap: () => widget.onOpen(workout),
          ),
      ],
    );
  }

  Widget _cell(ThemeData theme, DateTime day, Map<String, List<Workout>> byDay) {
    if (day.month != _month.month) return const SizedBox(height: 56);
    final colors = theme.colorScheme;
    final workouts = byDay[dateKey(day)] ?? const <Workout>[];
    final selected = isSameDay(day, _selected);
    final isToday = isSameDay(day, widget.today);
    final race = workouts.any((w) => w.type == WorkoutType.race);
    final foreground = selected ? colors.onPrimary : colors.onSurface;
    final names = workouts.isEmpty
        ? 'rest day'
        : workouts.map((w) => w.done ? '${w.title}, done' : w.title).join(', ');

    return Semantics(
      button: true,
      selected: selected,
      label: '${formatDate(day)}, $names',
      excludeSemantics: true,
      onTap: () => setState(() => _selected = day),
      child: InkWell(
        borderRadius: tileRadius,
        onTap: () => setState(() => _selected = day),
        child: Container(
          height: 56,
          margin: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary
                : race
                    ? colors.secondaryContainer
                    : null,
            border: isToday ? Border.all(color: colors.secondary, width: 2) : null,
            borderRadius: tileRadius,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: TextStyle(
                  color: foreground,
                  fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final workout in workouts.take(2))
                      Icon(
                        workout.done ? Icons.check_circle : workoutIcon(workout.type),
                        size: 16,
                        color: selected
                            ? foreground
                            : workout.isRun
                                ? colors.primary
                                : colors.onSurfaceVariant,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
