import 'dart:math' as math;

/// Training pace targets in seconds per kilometre.
class TrainingPaces {
  const TrainingPaces({
    required this.easyFast,
    required this.easySlow,
    required this.marathon,
    required this.threshold,
    required this.interval,
    required this.repetition,
  });

  final double easyFast;
  final double easySlow;
  final double marathon;
  final double threshold;
  final double interval;
  final double repetition;
}

/// Jack Daniels' VDOT model: one fitness number from a race or time trial,
/// from which training paces and race predictions follow.
class PaceModel {
  static const _marathonM = 42195.0;

  static double vdot(double distanceM, double timeS) {
    if (distanceM > _marathonM) {
      // The formula stops being realistic past the marathon, where runners slow
      // down much more, so longer races are first turned into a marathon time.
      timeS /= math.pow(distanceM / _marathonM, 1.15);
      distanceM = _marathonM;
    }
    final minutes = timeS / 60;
    final speed = distanceM / minutes; // metres per minute
    final vo2 = -4.60 + 0.182258 * speed + 0.000104 * speed * speed;
    final fraction = 0.8 +
        0.1894393 * math.exp(-0.012778 * minutes) +
        0.2989558 * math.exp(-0.1932605 * minutes);
    return vo2 / fraction;
  }

  /// Pace (seconds per km) at a fraction of [vdot].
  static double paceAt(double vdot, double fraction) {
    final target = vdot * fraction;
    final speed = (-0.182258 +
            math.sqrt(0.182258 * 0.182258 + 4 * 0.000104 * (4.60 + target))) /
        (2 * 0.000104);
    return 60000 / speed;
  }

  static TrainingPaces paces(double vdot) {
    // The formula makes easy running near walking pace for newer runners, so
    // easy pace is never more than about 2 minutes per km behind 5K pace.
    final fiveK = predictSeconds(vdot, 5000) / 5;
    return TrainingPaces(
      easyFast: math.min(paceAt(vdot, 0.70), fiveK + 90),
      easySlow: math.min(paceAt(vdot, 0.62), fiveK + 135),
      marathon: paceAt(vdot, 0.80),
      threshold: paceAt(vdot, 0.88),
      interval: paceAt(vdot, 0.975),
      repetition: paceAt(vdot, 1.05),
    );
  }

  /// Predicted finish time in seconds, found by bisection.
  static double predictSeconds(double target, double distanceM) {
    var low = distanceM / 10; // 10 m/s: faster than any runner
    var high = distanceM / 0.8;
    for (var i = 0; i < 60; i++) {
      final mid = (low + high) / 2;
      if (vdot(distanceM, mid) > target) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return (low + high) / 2;
  }
}
