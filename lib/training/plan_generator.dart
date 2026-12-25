import 'dart:math' as math;

import '../core/format.dart';
import '../core/ids.dart';
import '../models/plan.dart';
import 'pace_model.dart';

/// What the runner tells us when asking for a plan.
class PlanRequest {
  const PlanRequest({
    required this.goal,
    required this.startDate,
    required this.daysPerWeek,
    required this.longRunWeekday,
    this.goalTimeS,
    this.current5kTimeS,
    this.raceDate,
    this.currentWeeklyKm = 0,
  });

  final GoalDistance goal;
  final DateTime startDate;

  /// Running days, 3 to 6.
  final int daysPerWeek;

  /// DateTime.monday (1) to DateTime.sunday (7).
  final int longRunWeekday;
  final int? goalTimeS;

  /// Null means the runner cannot run 5 km without stopping yet.
  final int? current5kTimeS;
  final DateTime? raceDate;
  final double currentWeeklyKm;
}

class _Profile {
  const _Profile({
    required this.defaultWeeks,
    required this.minWeeks,
    required this.maxWeeks,
    required this.peakKm,
    required this.defaultKm,
    required this.longStartKm,
    required this.longPeakKm,
    required this.longStepKm,
    required this.longShare,
    required this.taper,
    required this.intervals,
    required this.tempos,
  });

  final int defaultWeeks;
  final int minWeeks;
  final int maxWeeks;

  /// Highest weekly distance when running 4 days a week.
  final double peakKm;

  /// Weekly distance assumed when the runner gives none.
  final double defaultKm;
  final double longStartKm;
  final double longPeakKm;

  /// Most the long run may grow from one build week to the next.
  final double longStepKm;

  /// Largest share of the week's distance the long run may take.
  final double longShare;

  /// Volume factors for the final weeks. The last one is race week.
  final List<double> taper;
  final List<List<int>> intervals; // [reps, metres]
  final List<List<int>> tempos; // [blocks, minutes]
}

const _profiles = <GoalDistance, _Profile>{
  GoalDistance.fiveK: _Profile(
    defaultWeeks: 8,
    minWeeks: 4,
    maxWeeks: 16,
    peakKm: 28,
    defaultKm: 12,
    longStartKm: 5,
    longPeakKm: 11,
    longStepKm: 1,
    longShare: 0.45,
    taper: [0.6],
    intervals: [[6, 400], [8, 400], [5, 600], [6, 600], [5, 800], [6, 800], [5, 1000], [4, 1200]],
    tempos: [[2, 8], [2, 10], [1, 15], [3, 8], [1, 20], [2, 12], [1, 22]],
  ),
  GoalDistance.tenK: _Profile(
    defaultWeeks: 10,
    minWeeks: 6,
    maxWeeks: 16,
    peakKm: 38,
    defaultKm: 18,
    longStartKm: 7,
    longPeakKm: 15,
    longStepKm: 1.5,
    longShare: 0.45,
    taper: [0.6],
    intervals: [[6, 600], [5, 800], [6, 800], [5, 1000], [6, 1000], [4, 1600], [5, 1600]],
    tempos: [[1, 15], [2, 10], [1, 20], [2, 15], [1, 25], [3, 10], [1, 30]],
  ),
  GoalDistance.half: _Profile(
    defaultWeeks: 12,
    minWeeks: 8,
    maxWeeks: 20,
    peakKm: 48,
    defaultKm: 24,
    longStartKm: 10,
    longPeakKm: 19,
    longStepKm: 1.5,
    longShare: 0.45,
    taper: [0.7, 0.5],
    intervals: [[6, 600], [5, 800], [6, 800], [4, 1200], [5, 1200], [4, 1600], [5, 1600]],
    tempos: [[2, 10], [1, 20], [2, 12], [1, 25], [2, 15], [3, 10], [3, 12]],
  ),
  GoalDistance.marathon: _Profile(
    defaultWeeks: 18,
    minWeeks: 12,
    maxWeeks: 24,
    peakKm: 62,
    defaultKm: 30,
    longStartKm: 14,
    longPeakKm: 32,
    longStepKm: 2.5,
    longShare: 0.55,
    taper: [0.75, 0.55, 0.35],
    intervals: [[6, 600], [8, 600], [6, 800], [8, 800], [5, 1000], [6, 1000], [4, 1600]],
    tempos: [[1, 20], [2, 12], [1, 25], [2, 15], [3, 10], [2, 20], [3, 12]],
  ),
};

/// Running days as offsets from the long run day.
const _layouts = <int, Map<int, String>>{
  3: {2: 'quality', 4: 'easy', 0: 'long'},
  4: {2: 'intervals', 3: 'easy', 5: 'tempo', 0: 'long'},
  5: {1: 'easy', 2: 'intervals', 3: 'easy', 5: 'tempo', 0: 'long'},
  6: {1: 'easy', 2: 'intervals', 3: 'easy', 4: 'easy', 5: 'tempo', 0: 'long'},
};

const _strengthDays = <int, List<int>>{3: [1, 5], 4: [1, 4], 5: [1, 4], 6: [1, 3]};

const _dayFactor = <int, double>{3: 0.8, 4: 1.0, 5: 1.15, 6: 1.3};

/// Rep lengths in metres, then the most seconds one rep and all reps may last.
const _repSizes = <int>[400, 600, 800, 1000, 1200, 1600];
const _maxRepS = 320;
const _maxFastS = 1440;

/// Run/walk sessions for someone who cannot yet run 5 km:
/// [repeats, run seconds, walk seconds], one row per week.
const _runWalk = <List<int>>[
  [8, 60, 90],
  [7, 90, 90],
  [6, 120, 90],
  [5, 180, 90],
  [4, 300, 120],
  [3, 480, 120],
  [2, 720, 120],
  [2, 900, 60],
  [1, 1800, 0],
];

TrainingPlan generatePlan(PlanRequest request) =>
    request.current5kTimeS == null ? _beginnerPlan(request) : _goalPlan(request);

DateTime _onOrAfter(DateTime day, int weekday) =>
    addDays(day, (weekday - day.weekday + 7) % 7);

/// Weekday for an offset from the long run day.
int _weekdayAt(int longRunWeekday, int offset) => (longRunWeekday - 1 + offset) % 7 + 1;

double _half(double v) => (v * 2).round() / 2;

double _oneDecimal(double v) => (v * 10).round() / 10;

/// Every fourth week is lighter, but never the last week before the taper.
bool _isRecovery(int index, int buildWeeks) =>
    (index + 1) % 4 == 0 && index != buildWeeks - 1;

TrainingPlan _goalPlan(PlanRequest r) {
  final profile = _profiles[r.goal]!;
  final days = r.daysPerWeek.clamp(3, 6).toInt();
  final start = dateOnly(r.startDate);
  final notes = <String>[];

  final startVdot = PaceModel.vdot(5000, r.current5kTimeS!.toDouble());
  final goalVdot =
      r.goalTimeS == null ? null : PaceModel.vdot(r.goal.meters, r.goalTimeS!.toDouble());

  // Without a race date the plan is long enough to reach the goal, counting on
  // about one VDOT point every five weeks.
  final neededWeeks = goalVdot == null ? 0 : ((goalVdot - startVdot) * 5).ceil();
  final ownWeeks = math.max(profile.defaultWeeks, math.min(neededWeeks, profile.maxWeeks));

  final chosenRace = r.raceDate == null ? null : dateOnly(r.raceDate!);
  // Weeks are counted back from race day, so the first one may be partial.
  final available = chosenRace == null ? null : (daysBetween(start, chosenRace) + 7) ~/ 7;
  final weeks =
      available == null ? ownWeeks : math.max(1, math.min(available, profile.maxWeeks));
  if (available != null && available < profile.minWeeks) {
    notes.add('Your race is only $available weeks away. A ${r.goal.label} build usually '
        'needs at least ${profile.minWeeks}, so treat this as a short sharpening block.');
  }
  // Without a race date, pick the long run day that starts week 1 closest to today.
  final raceDay =
      chosenRace ?? _onOrAfter(addDays(start, 7 * (weeks - 1) + 3), r.longRunWeekday);
  DateTime weekStart(int i) => addDays(raceDay, 1 - 7 * (weeks - i));

  // How far fitness can realistically move in this many weeks.
  final reachable = startVdot + weeks / 5;
  final endVdot =
      goalVdot == null ? reachable : math.max(startVdot, math.min(goalVdot, reachable));
  final raceKm = r.goal.meters / 1000;
  final racePace = goalVdot != null && goalVdot <= endVdot + 0.05
      ? r.goalTimeS! / raceKm
      : PaceModel.predictSeconds(endVdot, r.goal.meters) / raceKm;

  if (goalVdot != null && goalVdot > reachable + 0.5) {
    final realistic = (PaceModel.predictSeconds(endVdot, r.goal.meters) * 1000).round();
    notes.add('${formatDuration(r.goalTimeS! * 1000)} is ambitious for $weeks weeks. '
        'This plan builds toward about ${formatDuration(realistic)}. '
        'Start a new plan afterwards to close the gap.');
  }
  if (r.goal == GoalDistance.marathon) {
    if (r.currentWeeklyKm < 20) {
      notes.add('A marathon block is safest from a base of 20 km a week or more. '
          'If this feels like too much, train for a half marathon first.');
    }
    notes.add('Marathon times predicted from a 5K are optimistic. '
        'Let your long runs tell you the right marathon pace.');
  }

  // Weekly distance.
  final peakKm = profile.peakKm * _dayFactor[days]!;
  final startKm = r.currentWeeklyKm > 0
      ? math.min(math.max(r.currentWeeklyKm, 8.0), peakKm * 0.8)
      : math.min(profile.defaultKm * 0.7, peakKm * 0.8);
  final taper = weeks > profile.taper.length ? profile.taper : [profile.taper.last];
  final buildWeeks = weeks - taper.length;

  final volumes = <double>[];
  var level = startKm;
  for (var i = 0; i < buildWeeks; i++) {
    if (_isRecovery(i, buildWeeks)) {
      volumes.add(level * 0.8);
      continue;
    }
    if (i > 0) level = math.min(peakKm, level * 1.09);
    volumes.add(level);
  }
  for (final factor in taper) {
    volumes.add(level * factor);
  }

  // Long run distance.
  var buildCount = 0;
  for (var i = 0; i < buildWeeks; i++) {
    if (!_isRecovery(i, buildWeeks)) buildCount++;
  }
  // Time on feet is what counts, so long runs stop at about 3 hours 30.
  final startPaces = PaceModel.paces(startVdot);
  final longLimitKm = 210 * 60 / ((startPaces.easyFast + startPaces.easySlow) / 2);
  final longPeakKm = math.min(profile.longPeakKm, longLimitKm);
  var longKm = math.min(
    math.min(profile.longStartKm, longPeakKm),
    math.max(3.0, startKm * 0.4),
  );
  final longStep = math.min(
    profile.longStepKm,
    math.max(0.0, (longPeakKm - longKm) / math.max(1, buildCount - 1)),
  );
  final longs = <double>[];
  var peakLong = 3.0;
  for (var i = 0; i < buildWeeks; i++) {
    if (_isRecovery(i, buildWeeks)) {
      longs.add(math.max(3.0, longKm * 0.75));
      continue;
    }
    if (i > 0) longKm += longStep;
    longKm = math.max(3.0, math.min(longKm, math.min(volumes[i] * profile.longShare, longPeakKm)));
    longs.add(longKm);
    peakLong = math.max(peakLong, longKm);
  }
  for (var k = 0; k < taper.length - 1; k++) {
    longs.add(peakLong * (k == 0 ? 0.7 : 0.5));
  }
  if (r.goal == GoalDistance.marathon && buildWeeks >= 8 && peakLong < 27) {
    notes.add(longPeakKm < 27
        ? 'Long runs stop at about 3 hours 30, so yours peak near ${peakLong.round()} km. '
            'Walk breaks on race day are fine.'
        : 'Your longest run in this plan is ${peakLong.round()} km. Adding a running '
            'day gives the weekly distance needed to reach about 30 km.');
  }

  final planWeeks = <PlanWeek>[];
  var intervalCount = 0;
  var tempoCount = 0;

  for (var i = 0; i < weeks; i++) {
    final from = weekStart(i);
    final vdot = weeks <= 1 ? startVdot : startVdot + (endVdot - startVdot) * i / (weeks - 1);
    final paces = PaceModel.paces(vdot);
    final raceWeek = i == weeks - 1;
    final taperWeek = i >= buildWeeks;
    final recovery = !taperWeek && _isRecovery(i, buildWeeks);
    final workouts = <Workout>[];

    DateTime dayFor(int offset) =>
        _onOrAfter(from, _weekdayAt(r.longRunWeekday, offset));

    if (raceWeek) {
      workouts.addAll(_raceWeek(r, raceDay, racePace, paces));
    } else {
      final long = _half(longs[i]);
      var qualityKm = 0.0;
      final easyOffsets = <int>[];

      // Someone on a small weekly distance starts with one hard day, not two.
      final gentle = startKm < 16 && i < math.min(4, buildWeeks ~/ 2);
      // Warm-ups, fast reps and tempo minutes all scale with the week.
      final warmUpMin = volumes[i] < 20 ? 6 : (volumes[i] < 30 ? 8 : 10);
      final tempoCap = math.max(10, volumes[i].round());

      for (final entry in _layouts[days]!.entries) {
        var slot = entry.value;
        if (slot == 'quality') slot = i.isEven || gentle ? 'intervals' : 'tempo';
        if (slot == 'tempo' && (recovery || gentle)) slot = 'easy';

        if (slot == 'easy') {
          easyOffsets.add(entry.key);
        } else if (slot == 'intervals') {
          final spec = profile.intervals[math.min(intervalCount, profile.intervals.length - 1)];
          var reps = spec[0];
          var metres = spec[1];
          if (recovery || taperWeek) {
            reps = math.max(3, (reps * 0.6).round());
          } else {
            intervalCount++;
          }
          // Nobody can hold this effort for long, so when a rep would last over
          // about 5 minutes it becomes shorter and there are more of them.
          final longest = _repSizes.lastWhere(
            (m) => m / 1000 * paces.interval <= _maxRepS,
            orElse: () => _repSizes.first,
          );
          if (metres > longest) {
            reps = (reps * metres / longest).round();
            metres = longest;
          }
          // Fast running stays near 15% of the week and 24 minutes in total, but
          // never under 3 reps.
          final repS = metres / 1000 * paces.interval;
          final most = math.min(volumes[i] * 150 / metres, _maxFastS / repS).floor();
          reps = math.min(reps, math.max(3, most));
          final workout = _intervals(dayFor(entry.key), reps, metres, paces, warmUpMin);
          qualityKm += workout.distanceKm;
          workouts.add(workout);
        } else if (slot == 'tempo') {
          final spec = profile.tempos[math.min(tempoCount, profile.tempos.length - 1)];
          var minutes = spec[1];
          if (taperWeek) {
            minutes = math.max(8, (minutes * 0.6).round());
          } else {
            tempoCount++;
          }
          if (spec[0] * minutes > tempoCap) minutes = math.max(5, tempoCap ~/ spec[0]);
          final workout = _tempo(dayFor(entry.key), spec[0], minutes, paces, warmUpMin);
          qualityKm += workout.distanceKm;
          workouts.add(workout);
        } else {
          final fastFinish = (r.goal == GoalDistance.half || r.goal == GoalDistance.marathon) &&
              !recovery &&
              !taperWeek &&
              i >= buildWeeks ~/ 2 &&
              i.isOdd;
          final goalPace = PaceModel.predictSeconds(vdot, r.goal.meters) / raceKm;
          workouts.add(_longRun(dayFor(entry.key), long, paces, fastFinish ? goalPace : null));
        }
      }

      if (easyOffsets.isNotEmpty) {
        final remaining = volumes[i] - long - qualityKm;
        final shortest = volumes[i] < 16 ? 2.5 : 3.0;
        final each = _half(math.min(
          math.max(remaining / easyOffsets.length, shortest),
          math.max(shortest, long * 0.75),
        ));
        for (final offset in easyOffsets) {
          workouts.add(_easy(dayFor(offset), each, paces));
        }
      }

      final strength = _strengthDays[days]!;
      for (var n = 0; n < strength.length; n++) {
        if (taperWeek && n > 0) break;
        workouts.add(_strength(dayFor(strength[n]), (i + n).isEven ? 'legs-a' : 'legs-b'));
      }
    }

    workouts.removeWhere((w) => w.date.isBefore(start));
    workouts.sort((a, b) => a.date.compareTo(b.date));

    final phase = raceWeek
        ? 'Race week'
        : taperWeek
            ? 'Taper'
            : recovery
                ? 'Recovery'
                : i < buildWeeks / 3
                    ? 'Base'
                    : 'Build';
    planWeeks.add(PlanWeek(number: i + 1, phase: phase, start: from, workouts: workouts));
  }

  final firstKm = planWeeks.first.plannedKm;
  if (r.currentWeeklyKm > 0 && firstKm > r.currentWeeklyKm * 1.3) {
    notes.add('Week 1 is about ${firstKm.round()} km, well above the '
        '${r.currentWeeklyKm.round()} km you run now. '
        '${days > 3 ? 'Choose 3 running days if that is too much.' : 'Walk parts if you need to.'}');
  }

  return TrainingPlan(
    id: newId(),
    goal: r.goal,
    goalTimeS: r.goalTimeS,
    startDate: weekStart(0).isBefore(start) ? start : weekStart(0),
    raceDate: raceDay,
    daysPerWeek: days,
    startVdot: startVdot,
    weeks: planWeeks,
    notes: notes,
    updatedAt: DateTime.now().toUtc(),
  );
}

TrainingPlan _beginnerPlan(PlanRequest r) {
  const beginnerPace = 510.0; // 8:30 per km, used only for estimates
  final start = dateOnly(r.startDate);
  final weeks = <PlanWeek>[];
  var finish = start;

  for (var i = 0; i < _runWalk.length; i++) {
    final from = addDays(start, 7 * i);
    final spec = _runWalk[i];
    final dates = [
      for (final offset in const [2, 4, 0])
        _onOrAfter(from, _weekdayAt(r.longRunWeekday, offset)),
    ]..sort();
    final workouts = <Workout>[];

    for (var j = 0; j < dates.length; j++) {
      final last = i == _runWalk.length - 1 && j == dates.length - 1;
      final reps = spec[0];
      final runS = spec[1];
      final walkS = spec[2];
      final steps = <WorkoutStep>[
        const WorkoutStep(kind: StepKind.warmup, label: 'Brisk walk', durationS: 300),
        if (last)
          const WorkoutStep(kind: StepKind.run, label: 'Run 5 km', distanceM: 5000)
        else
          for (var n = 1; n <= reps; n++) ...[
            WorkoutStep(kind: StepKind.run, label: 'Run $n of $reps', durationS: runS),
            if (n < reps)
              WorkoutStep(kind: StepKind.walk, label: 'Walk', durationS: walkS),
          ],
        const WorkoutStep(kind: StepKind.cooldown, label: 'Cool down walk', durationS: 300),
      ];
      workouts.add(_runWorkout(
        date: dates[j],
        type: last ? WorkoutType.race : WorkoutType.runWalk,
        title: last ? 'Your first 5 km' : 'Run and walk',
        description: last
            ? 'Run the whole 5 km at a comfortable pace.'
            : '$reps x ${spokenDuration(runS)} easy running'
                '${reps > 1 ? ' with ${spokenDuration(walkS)} walking between' : ''}.',
        steps: steps,
        easyPace: beginnerPace,
      ));
      if (last) finish = dates[j];
    }

    workouts.add(_strength(_onOrAfter(from, _weekdayAt(r.longRunWeekday, 1)), 'legs-a'));
    workouts.add(_strength(_onOrAfter(from, _weekdayAt(r.longRunWeekday, 5)), 'mobility'));
    workouts.sort((a, b) => a.date.compareTo(b.date));
    weeks.add(PlanWeek(
      number: i + 1,
      phase: i == _runWalk.length - 1 ? 'First 5K' : 'Run and walk',
      start: from,
      workouts: workouts,
    ));
  }

  return TrainingPlan(
    id: newId(),
    goal: GoalDistance.fiveK,
    startDate: start,
    raceDate: finish,
    daysPerWeek: 3,
    startVdot: 0,
    weeks: weeks,
    notes: [
      'This plan takes you to 5 km non-stop with run and walk sessions, 3 days a week. '
          'Repeat a week if it felt very hard.',
      if (r.goal != GoalDistance.fiveK)
        'When you finish, create your ${r.goal.label} plan using your new 5K time.',
    ],
    updatedAt: DateTime.now().toUtc(),
  );
}

List<Workout> _raceWeek(
  PlanRequest r,
  DateTime raceDay,
  double racePace,
  TrainingPaces paces,
) {
  final marathon = r.goal == GoalDistance.marathon;
  return [
    _easy(addDays(raceDay, -4), marathon ? 6.0 : 4.0, paces),
    _strength(addDays(raceDay, -3), 'mobility'),
    _runWorkout(
      date: addDays(raceDay, -2),
      type: WorkoutType.easy,
      title: 'Shakeout run',
      description: 'Very easy. Finish with 4 short, quick strides of about 20 seconds.',
      steps: [
        WorkoutStep(
          kind: StepKind.run,
          label: 'Easy running',
          distanceM: 3000,
          paceFastS: paces.easyFast,
          paceSlowS: paces.easySlow,
          alertSlow: false,
        ),
      ],
      easyPace: paces.easySlow,
    ),
    _runWorkout(
      date: raceDay,
      type: WorkoutType.race,
      title: '${r.goal.label} race day',
      description: 'Aim for ${formatPace(racePace)} per km. '
          'Start a little slower than you want to.',
      steps: [
        WorkoutStep(
          kind: StepKind.run,
          label: '${r.goal.label} race',
          distanceM: r.goal.meters,
          paceFastS: racePace - 5,
          paceSlowS: racePace + 5,
        ),
      ],
      easyPace: paces.easySlow,
    ),
  ];
}

Workout _intervals(DateTime date, int reps, int metres, TrainingPaces paces, int warmUpMin) {
  // The fastest pace is only for reps of about 2 minutes or less.
  final sprint = metres <= 400 && metres / 1000 * paces.repetition <= 125;
  final pace = sprint ? paces.repetition : paces.interval;
  final repS = metres / 1000 * pace;
  final recovery = repS <= 150 ? 90 : (repS <= 240 ? 120 : 180);
  return _runWorkout(
    date: date,
    type: WorkoutType.intervals,
    title: '$reps x $metres m intervals',
    description: 'Fast reps at ${formatPace(pace)} per km, '
        '${spokenDuration(recovery)} easy jog between them.',
    steps: [
      _warmUp(paces, warmUpMin),
      for (var n = 1; n <= reps; n++) ...[
        WorkoutStep(
          kind: StepKind.run,
          label: 'Rep $n of $reps',
          distanceM: metres.toDouble(),
          paceFastS: pace - 8,
          paceSlowS: pace + 8,
        ),
        if (n < reps)
          WorkoutStep(kind: StepKind.recover, label: 'Easy jog', durationS: recovery),
      ],
      _coolDown(paces, warmUpMin),
    ],
    easyPace: paces.easySlow,
  );
}

Workout _tempo(DateTime date, int blocks, int minutes, TrainingPaces paces, int warmUpMin) {
  final pace = paces.threshold;
  final shape = blocks == 1 ? '$minutes minute' : '$blocks x $minutes minute';
  return _runWorkout(
    date: date,
    type: WorkoutType.tempo,
    title: '$shape tempo',
    description: 'Comfortably hard at ${formatPace(pace)} per km. '
        'You should manage only a few words at a time.',
    steps: [
      _warmUp(paces, warmUpMin),
      for (var n = 1; n <= blocks; n++) ...[
        WorkoutStep(
          kind: StepKind.run,
          label: blocks == 1 ? 'Tempo' : 'Tempo $n of $blocks',
          durationS: minutes * 60,
          paceFastS: pace - 8,
          paceSlowS: pace + 8,
        ),
        if (n < blocks)
          const WorkoutStep(kind: StepKind.recover, label: 'Easy jog', durationS: 120),
      ],
      _coolDown(paces, warmUpMin),
    ],
    easyPace: paces.easySlow,
  );
}

Workout _easy(DateTime date, double km, TrainingPaces paces) => _runWorkout(
      date: date,
      type: WorkoutType.easy,
      title: 'Easy run',
      description: 'Relaxed, conversational running at ${formatPace(paces.easyFast)} to '
          '${formatPace(paces.easySlow)} per km. Slower is fine.',
      steps: [
        WorkoutStep(
          kind: StepKind.run,
          label: 'Easy running',
          distanceM: km * 1000,
          paceFastS: paces.easyFast,
          paceSlowS: paces.easySlow,
          alertSlow: false,
        ),
      ],
      easyPace: paces.easySlow,
    );

Workout _longRun(DateTime date, double km, TrainingPaces paces, double? finishPace) {
  final finishM = finishPace == null ? 0.0 : (km / 3).roundToDouble() * 1000;
  return _runWorkout(
    date: date,
    type: WorkoutType.long,
    title: finishPace == null ? 'Long run' : 'Long run with race-pace finish',
    description: finishPace == null
        ? 'Steady and easy. Time on your feet matters more than speed.'
        : 'Easy at first, then the last ${(finishM / 1000).round()} km at '
            '${formatPace(finishPace)} per km.',
    steps: [
      WorkoutStep(
        kind: StepKind.run,
        label: 'Easy running',
        distanceM: km * 1000 - finishM,
        paceFastS: paces.easyFast,
        paceSlowS: paces.easySlow,
        alertSlow: false,
      ),
      if (finishPace != null)
        WorkoutStep(
          kind: StepKind.run,
          label: 'Race pace',
          distanceM: finishM,
          paceFastS: finishPace - 8,
          paceSlowS: finishPace + 8,
        ),
    ],
    easyPace: paces.easySlow,
  );
}

WorkoutStep _warmUp(TrainingPaces paces, int minutes) => WorkoutStep(
      kind: StepKind.warmup,
      label: 'Warm up',
      durationS: minutes * 60,
      paceFastS: paces.easyFast,
      paceSlowS: paces.easySlow,
      alertSlow: false,
    );

WorkoutStep _coolDown(TrainingPaces paces, int minutes) => WorkoutStep(
      kind: StepKind.cooldown,
      label: 'Cool down',
      durationS: minutes * 60,
      paceFastS: paces.easyFast,
      paceSlowS: paces.easySlow,
      alertSlow: false,
    );

Workout _strength(DateTime date, String routineId) {
  final title = switch (routineId) {
    'legs-a' => 'Leg strength A',
    'legs-b' => 'Leg strength B',
    _ => 'Mobility',
  };
  return Workout(
    id: newId(),
    date: date,
    type: WorkoutType.strength,
    title: title,
    description: routineId == 'mobility'
        ? 'Gentle stretching to stay loose.'
        : 'Legs, hips and core work that protects you from injury.',
    durationMin: routineId == 'mobility' ? 15 : 25,
    routineId: routineId,
  );
}

Workout _runWorkout({
  required DateTime date,
  required WorkoutType type,
  required String title,
  required String description,
  required List<WorkoutStep> steps,
  required double easyPace,
}) {
  var km = 0.0;
  var seconds = 0.0;
  for (final step in steps) {
    final fast = step.paceFastS;
    final slow = step.paceSlowS;
    final walking = step.kind == StepKind.walk ||
        (step.durationS != null && step.label.contains('walk'));
    final pace = fast != null && slow != null
        ? (fast + slow) / 2
        : (walking ? 720.0 : easyPace);
    final distance = step.distanceM;
    if (distance != null) {
      km += distance / 1000;
      seconds += distance / 1000 * pace;
    } else {
      final duration = step.durationS ?? 0;
      seconds += duration;
      km += duration / pace;
    }
  }
  return Workout(
    id: newId(),
    date: date,
    type: type,
    title: title,
    description: description,
    distanceKm: _oneDecimal(km),
    durationMin: (seconds / 60).round(),
    steps: steps,
  );
}
