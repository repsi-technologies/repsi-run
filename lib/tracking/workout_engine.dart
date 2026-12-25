import 'dart:math' as math;

import '../core/format.dart';
import '../models/plan.dart';

/// Walks the runner through the steps of a workout and decides what to say.
class WorkoutEngine {
  WorkoutEngine(this.steps, {this.paceAlerts = true}) : finished = steps.isEmpty;

  final List<WorkoutStep> steps;
  final bool paceAlerts;

  int index = 0;
  bool finished;

  double _stepStartM = 0;
  int _stepStartMs = 0;
  int _lastPaceCueMs = 0;
  bool _announcedFirst = false;
  bool _announcedEnding = false;

  WorkoutStep? get current => finished ? null : steps[index];

  WorkoutStep? get next => finished || index + 1 >= steps.length ? null : steps[index + 1];

  double? remainingMeters(double distanceM) {
    final target = current?.distanceM;
    if (target == null) return null;
    return math.max(0.0, target - (distanceM - _stepStartM));
  }

  int? remainingSeconds(int activeMs) {
    final target = current?.durationS;
    if (target == null) return null;
    return math.max(0, target - ((activeMs - _stepStartMs) ~/ 1000));
  }

  /// Call about once a second. Returns phrases to speak.
  List<String> update({
    required double distanceM,
    required int activeMs,
    double? currentPaceS,
  }) {
    final cues = <String>[];
    if (finished) return cues;
    if (!_announcedFirst) {
      _announcedFirst = true;
      cues.add(_describe(steps[index]));
    }
    while (!finished && _isComplete(distanceM, activeMs)) {
      _advance(distanceM, activeMs);
      cues.add(finished ? 'Workout complete. Great work.' : _describe(steps[index]));
    }
    if (finished) return cues;

    final step = steps[index];
    if (!_announcedEnding) {
      final seconds = remainingSeconds(activeMs);
      final meters = remainingMeters(distanceM);
      if (seconds != null && step.durationS! >= 60 && seconds <= 10 && seconds > 0) {
        _announcedEnding = true;
        cues.add('10 seconds left.');
      } else if (meters != null && step.distanceM! >= 600 && meters <= 100 && meters > 0) {
        _announcedEnding = true;
        cues.add('100 metres to go.');
      }
    }

    final fast = step.paceFastS;
    final slow = step.paceSlowS;
    if (paceAlerts &&
        currentPaceS != null &&
        fast != null &&
        slow != null &&
        activeMs - _stepStartMs >= 20000 &&
        activeMs - _lastPaceCueMs >= 30000) {
      if (currentPaceS < fast) {
        _lastPaceCueMs = activeMs;
        cues.add('Ease off. You are faster than target.');
      } else if (currentPaceS > slow && step.alertSlow) {
        _lastPaceCueMs = activeMs;
        cues.add('Pick it up a little.');
      }
    }
    return cues;
  }

  /// Jumps to the next step (the skip button).
  List<String> skip(double distanceM, int activeMs) {
    if (finished) return [];
    _stepStartM = distanceM;
    _stepStartMs = activeMs;
    _announcedEnding = false;
    if (index + 1 >= steps.length) {
      finished = true;
      return ['Workout complete.'];
    }
    index++;
    return [_describe(steps[index])];
  }

  bool _isComplete(double distanceM, int activeMs) {
    final step = steps[index];
    final meters = step.distanceM;
    if (meters != null) return distanceM - _stepStartM >= meters;
    final seconds = step.durationS;
    if (seconds != null) return activeMs - _stepStartMs >= seconds * 1000;
    return false;
  }

  void _advance(double distanceM, int activeMs) {
    final step = steps[index];
    final meters = step.distanceM;
    final seconds = step.durationS;
    // Carry over the exact boundary so small overshoots do not add up.
    _stepStartM = meters != null ? _stepStartM + meters : distanceM;
    _stepStartMs = seconds != null ? _stepStartMs + seconds * 1000 : activeMs;
    _announcedEnding = false;
    if (index + 1 >= steps.length) {
      finished = true;
    } else {
      index++;
    }
  }

  String _describe(WorkoutStep step) {
    final text = StringBuffer(step.label);
    final meters = step.distanceM;
    final seconds = step.durationS;
    if (meters != null) {
      text.write(', ${spokenDistance(meters)}');
    } else if (seconds != null) {
      text.write(', ${spokenDuration(seconds)}');
    }
    final fast = step.paceFastS;
    final slow = step.paceSlowS;
    if (fast != null && slow != null) {
      text.write('. Target pace ${spokenPace(fast)} to ${spokenPace(slow)} per kilometre');
    }
    return '$text.';
  }
}
