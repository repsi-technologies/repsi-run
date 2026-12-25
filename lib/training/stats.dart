import 'dart:math' as math;

import '../core/format.dart';
import '../models/run.dart';
import 'pace_model.dart';

/// Distances for personal records.
const recordDistances = <String, double>{
  '1k': 1000,
  '5k': 5000,
  '10k': 10000,
  'half': 21097.5,
  'marathon': 42195,
};

const recordLabels = <String, String>{
  '1k': '1 km',
  '5k': '5K',
  '10k': '10K',
  'half': 'Half marathon',
  'marathon': 'Marathon',
};

/// Fastest time (ms) over [targetM] anywhere inside a run, or null if the run
/// is shorter than that.
int? bestEffortMs(List<TrackPoint> points, double targetM) {
  if (points.length < 2 || points.last.distanceM - points.first.distanceM < targetM) {
    return null;
  }
  int? best;
  var i = 0;
  for (var j = 1; j < points.length; j++) {
    final startDistance = points[j].distanceM - targetM;
    if (startDistance < points.first.distanceM) continue;
    while (i + 1 < j && points[i + 1].distanceM <= startDistance) {
      i++;
    }
    final a = points[i];
    final b = points[i + 1];
    final span = b.distanceM - a.distanceM;
    final f = span <= 0 ? 0.0 : math.min(1.0, math.max(0.0, (startDistance - a.distanceM) / span));
    final startMs = a.tMs + (b.tMs - a.tMs) * f;
    final duration = (points[j].tMs - startMs).round();
    if (duration > 0 && (best == null || duration < best)) best = duration;
  }
  return best;
}

Map<String, int> computeBestEfforts(List<TrackPoint> points) {
  final efforts = <String, int>{};
  for (final entry in recordDistances.entries) {
    final time = bestEffortMs(points, entry.value);
    if (time != null) efforts[entry.key] = time;
  }
  return efforts;
}

/// Monday of the week containing [d].
DateTime weekStartOf(DateTime d) => addDays(dateOnly(d), 1 - d.weekday);

/// Kilometres run from [from] (inclusive) to [to] (exclusive).
double kmBetween(List<Run> runs, DateTime from, DateTime to) {
  var meters = 0.0;
  for (final run in runs) {
    final day = dateOnly(run.startedAt.toLocal());
    if (!day.isBefore(from) && day.isBefore(to)) meters += run.distanceM;
  }
  return meters / 1000;
}

class WeekTotal {
  const WeekTotal(this.weekStart, this.km);

  final DateTime weekStart;
  final double km;
}

/// The last [weeks] weeks, oldest first, including the current one.
List<WeekTotal> weeklyTotals(List<Run> runs, DateTime today, {int weeks = 12}) {
  final current = weekStartOf(today);
  return [
    for (var i = weeks - 1; i >= 0; i--)
      WeekTotal(
        addDays(current, -7 * i),
        kmBetween(runs, addDays(current, -7 * i), addDays(current, 7 - 7 * i)),
      ),
  ];
}

/// Consecutive weeks with at least one run. A week that has only just started
/// does not break the streak.
int weeklyStreak(List<Run> runs, DateTime today) {
  var week = weekStartOf(today);
  var streak = 0;
  if (kmBetween(runs, week, addDays(week, 7)) == 0) week = addDays(week, -7);
  while (kmBetween(runs, week, addDays(week, 7)) > 0) {
    streak++;
    week = addDays(week, -7);
  }
  return streak;
}

/// The run holding the record for each distance.
Map<String, Run> personalBests(List<Run> runs) {
  final best = <String, Run>{};
  for (final run in runs) {
    for (final entry in run.bestEffortsMs.entries) {
      final current = best[entry.key];
      if (current == null || entry.value < current.bestEffortsMs[entry.key]!) {
        best[entry.key] = run;
      }
    }
  }
  return best;
}

/// Fitness estimate from the strongest effort of the last 90 days. Returns null
/// until there is a run of at least 3 km.
double? currentVdot(List<Run> runs, DateTime today) {
  final since = addDays(dateOnly(today), -90);
  double? best;
  void consider(double meters, int ms) {
    final value = PaceModel.vdot(meters, ms / 1000);
    if (best == null || value > best!) best = value;
  }

  for (final run in runs) {
    if (run.startedAt.toLocal().isBefore(since)) continue;
    if (run.distanceM >= 3000 && run.movingMs > 0) consider(run.distanceM, run.movingMs);
    for (final key in const ['5k', '10k', 'half', 'marathon']) {
      final ms = run.bestEffortsMs[key];
      if (ms != null) consider(recordDistances[key]!, ms);
    }
  }
  return best;
}
