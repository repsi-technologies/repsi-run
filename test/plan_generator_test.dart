import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_run/models/plan.dart';
import 'package:repsi_run/models/settings.dart';
import 'package:repsi_run/training/plan_generator.dart';

// A Monday, so week 1 is a full week when the long run is on Sunday.
final _start = DateTime(2027, 1, 4);

TrainingPlan _plan({
  GoalDistance goal = GoalDistance.fiveK,
  int days = 4,
  int? current5k = 32 * 60,
  int? goalTime,
  DateTime? raceDate,
  double weeklyKm = 10,
  double? distanceM,
  Experience experience = Experience.regular,
  double? weightKg,
  double? heightCm,
}) =>
    generatePlan(PlanRequest(
      goal: goal,
      startDate: _start,
      daysPerWeek: days,
      longRunWeekday: DateTime.sunday,
      goalTimeS: goalTime,
      current5kTimeS: current5k,
      raceDate: raceDate,
      currentWeeklyKm: weeklyKm,
      distanceM: distanceM,
      experience: experience,
      weightKg: weightKg,
      heightCm: heightCm,
    ));

double _longRunKm(PlanWeek week) => week.workouts
    .where((w) => w.type == WorkoutType.long)
    .fold(0.0, (km, w) => math.max(km, w.distanceKm));

void main() {
  test('a 5K plan has 8 weeks and ends with the race', () {
    final plan = _plan();
    expect(plan.weeks, hasLength(8));
    expect(plan.weeks.last.phase, 'Race week');
    expect(plan.raceDate.weekday, DateTime.sunday);
    expect(plan.workoutsOn(plan.raceDate).first.type, WorkoutType.race);
  });

  test('the plan gets longer when the goal needs more time', () {
    final plan = _plan(current5k: 33 * 60, goalTime: 29 * 60 + 59);
    expect(plan.weeks.length, greaterThan(8));
    expect(plan.weeks.length, lessThanOrEqualTo(16));
  });

  test('a small weekly distance starts with one hard day', () {
    final plan = _plan(weeklyKm: 10);
    final hard = plan.weeks.first.workouts.where(
      (w) => w.type == WorkoutType.intervals || w.type == WorkoutType.tempo,
    );
    expect(hard, hasLength(1));
    expect(plan.weeks.first.plannedKm, lessThan(15));
  });

  test('every week before race week has the chosen number of runs', () {
    for (var days = 3; days <= 6; days++) {
      final plan = _plan(days: days);
      for (final week in plan.weeks.take(plan.weeks.length - 1)) {
        expect(
          week.workouts.where((w) => w.isRun),
          hasLength(days),
          reason: '$days days, week ${week.number}',
        );
      }
    }
  });

  test('a marathon long run builds gradually to about 30 km', () {
    final plan = _plan(
      goal: GoalDistance.marathon,
      current5k: 27 * 60,
      weeklyKm: 30,
    );
    expect(plan.weeks, hasLength(18));

    var peak = _longRunKm(plan.weeks.first);
    for (final week in plan.weeks.skip(1)) {
      final long = _longRunKm(week);
      expect(long, lessThanOrEqualTo(peak + 3), reason: 'week ${week.number}');
      peak = math.max(peak, long);
    }
    expect(peak, inInclusiveRange(28, 33));

    final lastBeforeRace = plan.weeks[plan.weeks.length - 2];
    expect(_longRunKm(lastBeforeRace), lessThan(peak));
  });

  test('a slower runner is not sent out for more than about 3 hours 30', () {
    final plan = _plan(goal: GoalDistance.marathon, current5k: 40 * 60, weeklyKm: 25);
    for (final workout in plan.allWorkouts.where((w) => w.type == WorkoutType.long)) {
      expect(workout.durationMin, lessThanOrEqualTo(215));
    }
    expect(plan.notes.join(), contains('3 hours 30'));
  });

  test('interval reps last about 5 minutes at most', () {
    for (final minutes in [20, 28, 40]) {
      final plan = _plan(
        goal: GoalDistance.marathon,
        current5k: minutes * 60,
        weeklyKm: 30,
      );
      for (final workout in plan.allWorkouts.where((w) => w.type == WorkoutType.intervals)) {
        for (final step in workout.steps.where((s) => s.kind == StepKind.run)) {
          final pace = (step.paceFastS! + step.paceSlowS!) / 2;
          expect(step.distanceM! / 1000 * pace, lessThan(321), reason: '5K in $minutes minutes');
        }
      }
    }
  });

  test('a short timeline is flagged and keeps the race date', () {
    final race = DateTime(2027, 1, 24);
    final plan = _plan(raceDate: race);
    expect(plan.weeks, hasLength(3));
    expect(plan.raceDate, race);
    expect(plan.notes, isNotEmpty);
  });

  test('someone who cannot run 5 km gets run and walk weeks', () {
    final plan = _plan(current5k: null);
    expect(plan.weeks, hasLength(9));
    for (final week in plan.weeks) {
      expect(week.workouts.where((w) => w.isRun), hasLength(3));
    }
    expect(plan.weeks.last.workouts.where((w) => w.type == WorkoutType.race), hasLength(1));
  });

  test('an ultra plan has back-to-back runs and long runs of 5 hours at most', () {
    for (final km in [50.0, 80.0, 100.0]) {
      for (var days = 3; days <= 6; days++) {
        final plan = _plan(
          goal: GoalDistance.ultra,
          distanceM: km * 1000,
          days: days,
          current5k: 27 * 60,
          weeklyKm: 40,
        );
        expect(plan.goalLabel, '${km.round()} km ultra');
        expect(plan.workoutsOn(plan.raceDate).first.steps.single.distanceM, km * 1000);
        var peak = 0.0;
        for (final week in plan.weeks.take(plan.weeks.length - 1)) {
          expect(week.workouts.where((w) => w.isRun), hasLength(days));
          final long = _longRunKm(week);
          if (peak > 0) expect(long, lessThanOrEqualTo(peak + 3));
          peak = math.max(peak, long);
        }
        expect(peak, greaterThan(24), reason: '$km km on $days days');
        for (final w in plan.allWorkouts.where((w) => w.type == WorkoutType.long)) {
          expect(w.durationMin, lessThanOrEqualTo(306));
        }
        final second = plan.allWorkouts.where((w) => w.title == 'Back-to-back run');
        expect(second.isNotEmpty, days > 3);
      }
    }
  });

  test('ultra race times slow down more than the marathon formula says', () {
    final plan = _plan(goal: GoalDistance.ultra, distanceM: 100000, current5k: 25 * 60);
    expect(plan.workoutsOn(plan.raceDate).first.durationMin, inInclusiveRange(560, 720));
  });

  test('a custom distance trains like the nearest standard race', () {
    for (final (km, weeks) in [(5.0, 8), (12.0, 10), (18.0, 12), (30.0, 18), (60.0, 20)]) {
      final plan = _plan(goal: GoalDistance.custom, distanceM: km * 1000);
      expect(plan.weeks, hasLength(weeks), reason: '$km km');
      expect(plan.goalLabel, '${km.round()} km');
      expect(plan.workoutsOn(plan.raceDate).first.distanceKm, km);
    }
  });

  test('experience changes how much and how hard the plan is', () {
    double peak(Experience e) => _plan(
          goal: GoalDistance.half,
          experience: e,
          weeklyKm: 30,
        ).weeks.map((w) => w.plannedKm).reduce(math.max);
    expect(peak(Experience.beginner), lessThan(peak(Experience.regular)));
    expect(peak(Experience.regular), lessThan(peak(Experience.experienced)));

    final plan = _plan(goal: GoalDistance.half, experience: Experience.beginner, weeklyKm: 30);
    expect(
      plan.weeks.first.workouts.where(
        (w) => w.type == WorkoutType.intervals || w.type == WorkoutType.tempo,
      ),
      hasLength(1),
    );
  });

  test('a heavier runner gets no jumping, and a very light one gets advice', () {
    final heavy = _plan(weightKg: 105, heightCm: 172);
    expect(heavy.allWorkouts.where((w) => w.routineId == 'legs-b'), isEmpty);
    expect(heavy.notes.join(), contains('knees'));
    expect(_plan(weightKg: 48, heightCm: 172).notes.join(), contains('Eat enough'));
    expect(_plan(weightKg: 65, heightCm: 172).notes.join(), isNot(contains('doctor')));
  });

  test('a plan survives being saved and loaded', () {
    final plan = _plan(goal: GoalDistance.half);
    final copy = TrainingPlan.fromJson(plan.toJson());
    expect(
      copy.allWorkouts.map((w) => w.id).toList(),
      plan.allWorkouts.map((w) => w.id).toList(),
    );
    expect(copy.goal, plan.goal);
    expect(copy.raceDate, plan.raceDate);

    final ultra = _plan(goal: GoalDistance.ultra, distanceM: 80000, weeklyKm: 40);
    expect(TrainingPlan.fromJson(ultra.toJson()).goalLabel, '80 km ultra');
  });
}
