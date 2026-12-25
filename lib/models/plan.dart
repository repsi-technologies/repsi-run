import '../core/format.dart';

enum GoalDistance { fiveK, tenK, half, marathon, ultra, custom }

extension GoalDistanceInfo on GoalDistance {
  String get label => switch (this) {
        GoalDistance.fiveK => '5K',
        GoalDistance.tenK => '10K',
        GoalDistance.half => 'Half marathon',
        GoalDistance.marathon => 'Marathon',
        GoalDistance.ultra => 'Ultra',
        GoalDistance.custom => 'My own distance',
      };

  /// The usual race distance. Ultra and custom plans carry their own.
  double get meters => switch (this) {
        GoalDistance.fiveK => 5000,
        GoalDistance.tenK => 10000,
        GoalDistance.half => 21097.5,
        GoalDistance.marathon => 42195,
        GoalDistance.ultra => 50000,
        GoalDistance.custom => 5000,
      };
}

/// The race name to show: "Half marathon", "80 km ultra" or "12.5 km".
String goalName(GoalDistance goal, double meters) {
  final km = meters / 1000;
  final text = km == km.roundToDouble() ? '${km.round()}' : km.toStringAsFixed(1);
  return switch (goal) {
    GoalDistance.ultra => '$text km ultra',
    GoalDistance.custom => '$text km',
    _ => goal.label,
  };
}

enum WorkoutType { easy, long, tempo, intervals, runWalk, strength, race }

extension WorkoutTypeInfo on WorkoutType {
  String get label => switch (this) {
        WorkoutType.easy => 'Easy run',
        WorkoutType.long => 'Long run',
        WorkoutType.tempo => 'Tempo run',
        WorkoutType.intervals => 'Intervals',
        WorkoutType.runWalk => 'Run and walk',
        WorkoutType.strength => 'Strength',
        WorkoutType.race => 'Race',
      };
}

enum StepKind { warmup, run, recover, walk, cooldown }

/// One part of a guided workout, ended by a distance or a duration.
class WorkoutStep {
  const WorkoutStep({
    required this.kind,
    required this.label,
    this.durationS,
    this.distanceM,
    this.paceFastS,
    this.paceSlowS,
    this.alertSlow = true,
  });

  final StepKind kind;
  final String label;
  final int? durationS;
  final double? distanceM;

  /// Target pace range in seconds per km. "Fast" is the smaller number.
  final double? paceFastS;
  final double? paceSlowS;

  /// False on easy running, where going slower than target is fine.
  final bool alertSlow;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'label': label,
        'duration_s': durationS,
        'distance_m': distanceM,
        'pace_fast_s': paceFastS,
        'pace_slow_s': paceSlowS,
        'alert_slow': alertSlow,
      };

  factory WorkoutStep.fromJson(Map<String, dynamic> j) => WorkoutStep(
        kind: StepKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => StepKind.run),
        label: j['label'] as String,
        durationS: (j['duration_s'] as num?)?.toInt(),
        distanceM: (j['distance_m'] as num?)?.toDouble(),
        paceFastS: (j['pace_fast_s'] as num?)?.toDouble(),
        paceSlowS: (j['pace_slow_s'] as num?)?.toDouble(),
        alertSlow: j['alert_slow'] as bool? ?? true,
      );
}

class Workout {
  const Workout({
    required this.id,
    required this.date,
    required this.type,
    required this.title,
    required this.description,
    this.distanceKm = 0,
    this.durationMin = 0,
    this.steps = const [],
    this.routineId,
    this.done = false,
    this.runId,
  });

  final String id;
  final DateTime date;
  final WorkoutType type;
  final String title;
  final String description;

  /// Estimated distance and time, used for weekly totals.
  final double distanceKm;
  final int durationMin;
  final List<WorkoutStep> steps;

  /// Set for strength workouts: which routine to show.
  final String? routineId;
  final bool done;
  final String? runId;

  bool get isRun => type != WorkoutType.strength;

  Workout copyWith({bool? done, String? runId}) => Workout(
        id: id,
        date: date,
        type: type,
        title: title,
        description: description,
        distanceKm: distanceKm,
        durationMin: durationMin,
        steps: steps,
        routineId: routineId,
        done: done ?? this.done,
        runId: runId ?? this.runId,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': dateKey(date),
        'type': type.name,
        'title': title,
        'description': description,
        'distance_km': distanceKm,
        'duration_min': durationMin,
        'steps': steps.map((s) => s.toJson()).toList(),
        'routine_id': routineId,
        'done': done,
        'run_id': runId,
      };

  factory Workout.fromJson(Map<String, dynamic> j) => Workout(
        id: j['id'] as String,
        date: parseDateKey(j['date'] as String),
        type: WorkoutType.values
            .firstWhere((t) => t.name == j['type'], orElse: () => WorkoutType.easy),
        title: j['title'] as String,
        description: j['description'] as String,
        distanceKm: (j['distance_km'] as num? ?? 0).toDouble(),
        durationMin: (j['duration_min'] as num? ?? 0).toInt(),
        steps: (j['steps'] as List<dynamic>? ?? const [])
            .map((s) => WorkoutStep.fromJson(Map<String, dynamic>.from(s as Map)))
            .toList(),
        routineId: j['routine_id'] as String?,
        done: j['done'] as bool? ?? false,
        runId: j['run_id'] as String?,
      );
}

/// Seven days of training, starting on [start].
class PlanWeek {
  const PlanWeek({
    required this.number,
    required this.phase,
    required this.start,
    required this.workouts,
  });

  final int number;
  final String phase;
  final DateTime start;
  final List<Workout> workouts;

  double get plannedKm => workouts.fold(0.0, (sum, w) => sum + w.distanceKm);

  double get doneKm =>
      workouts.where((w) => w.done).fold(0.0, (sum, w) => sum + w.distanceKm);

  PlanWeek withWorkouts(List<Workout> updated) =>
      PlanWeek(number: number, phase: phase, start: start, workouts: updated);

  Map<String, dynamic> toJson() => {
        'number': number,
        'phase': phase,
        'start': dateKey(start),
        'workouts': workouts.map((w) => w.toJson()).toList(),
      };

  factory PlanWeek.fromJson(Map<String, dynamic> j) => PlanWeek(
        number: (j['number'] as num).toInt(),
        phase: j['phase'] as String,
        start: parseDateKey(j['start'] as String),
        workouts: (j['workouts'] as List<dynamic>)
            .map((w) => Workout.fromJson(Map<String, dynamic>.from(w as Map)))
            .toList(),
      );
}

class TrainingPlan {
  const TrainingPlan({
    required this.id,
    required this.goal,
    required this.startDate,
    required this.raceDate,
    required this.daysPerWeek,
    required this.startVdot,
    required this.weeks,
    required this.updatedAt,
    this.goalTimeS,
    double? distanceM,
    this.notes = const [],
  }) : _distanceM = distanceM;

  final String id;
  final GoalDistance goal;
  final double? _distanceM;
  final int? goalTimeS;
  final DateTime startDate;
  final DateTime raceDate;
  final int daysPerWeek;
  final double startVdot;
  final List<PlanWeek> weeks;

  /// Warnings and advice to show with the plan.
  final List<String> notes;
  final DateTime updatedAt;

  double get distanceM => _distanceM ?? goal.meters;

  String get goalLabel => goalName(goal, distanceM);

  Iterable<Workout> get allWorkouts => weeks.expand((w) => w.workouts);

  Workout? workoutById(String id) {
    for (final w in allWorkouts) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Runs come before strength sessions.
  List<Workout> workoutsOn(DateTime day) {
    final found = allWorkouts.where((w) => isSameDay(w.date, day)).toList();
    found.sort((a, b) => (a.isRun ? 0 : 1) - (b.isRun ? 0 : 1));
    return found;
  }

  Workout? nextWorkoutAfter(DateTime day) {
    final later = allWorkouts.where((w) => w.date.isAfter(day) && !w.done).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return later.isEmpty ? null : later.first;
  }

  PlanWeek? weekContaining(DateTime day) {
    for (final week in weeks) {
      final offset = daysBetween(week.start, day);
      if (offset >= 0 && offset < 7) return week;
    }
    return null;
  }

  TrainingPlan withWorkout(Workout updated, DateTime now) => TrainingPlan(
        id: id,
        goal: goal,
        goalTimeS: goalTimeS,
        distanceM: distanceM,
        startDate: startDate,
        raceDate: raceDate,
        daysPerWeek: daysPerWeek,
        startVdot: startVdot,
        notes: notes,
        updatedAt: now,
        weeks: [
          for (final week in weeks)
            week.withWorkouts([
              for (final w in week.workouts) w.id == updated.id ? updated : w,
            ]),
        ],
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'goal': goal.name,
        'goal_time_s': goalTimeS,
        'distance_m': distanceM,
        'start_date': dateKey(startDate),
        'race_date': dateKey(raceDate),
        'days_per_week': daysPerWeek,
        'start_vdot': startVdot,
        'weeks': weeks.map((w) => w.toJson()).toList(),
        'notes': notes,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory TrainingPlan.fromJson(Map<String, dynamic> j) => TrainingPlan(
        id: j['id'] as String,
        goal: GoalDistance.values
            .firstWhere((g) => g.name == j['goal'], orElse: () => GoalDistance.fiveK),
        goalTimeS: (j['goal_time_s'] as num?)?.toInt(),
        distanceM: (j['distance_m'] as num?)?.toDouble(),
        startDate: parseDateKey(j['start_date'] as String),
        raceDate: parseDateKey(j['race_date'] as String),
        daysPerWeek: (j['days_per_week'] as num).toInt(),
        startVdot: (j['start_vdot'] as num).toDouble(),
        weeks: (j['weeks'] as List<dynamic>)
            .map((w) => PlanWeek.fromJson(Map<String, dynamic>.from(w as Map)))
            .toList(),
        notes: (j['notes'] as List<dynamic>? ?? const []).cast<String>(),
        updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
      );
}
