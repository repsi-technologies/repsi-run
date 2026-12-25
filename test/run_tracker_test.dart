import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_run/training/stats.dart';
import 'package:repsi_run/tracking/run_tracker.dart';

/// Degrees of latitude in one metre.
const _degreesPerMetre = 1 / 111194.93;

final _start = DateTime.utc(2027, 1, 4, 6);

/// A fix [second] seconds into the run, [metres] north of the start.
GpsFix _fix(int second, double metres, {double speed = 3.5, double accuracy = 5}) => GpsFix(
      lat: 12 + metres * _degreesPerMetre,
      lng: 77,
      time: _start.add(Duration(seconds: second)),
      accuracy: accuracy,
      speed: speed,
    );

/// Runs north at 3.5 m/s from second [from] to second [to].
void _run(RunTracker tracker, int from, int to) {
  for (var s = from; s <= to; s++) {
    tracker.addFix(_fix(s, s * 3.5), _start.add(Duration(seconds: s)));
  }
}

void main() {
  test('measures distance, time, pace and splits', () {
    final tracker = RunTracker(startedAt: _start);
    _run(tracker, 0, 600);

    expect(tracker.distanceM, closeTo(2100, 5));
    expect(tracker.movingMs, 600000);
    expect(tracker.currentPaceSecPerKm, closeTo(285.7, 3));
    expect(tracker.splits, hasLength(2));
    expect(tracker.splits.first.paceSecPerKm, closeTo(285.7, 2));
    expect(tracker.splitsWithPartial(), hasLength(3));
    expect(bestEffortMs(tracker.points, 1000), closeTo(285714, 3000));
  });

  test('ignores poor fixes and impossible jumps', () {
    final tracker = RunTracker(startedAt: _start);
    _run(tracker, 0, 10);
    final before = tracker.distanceM;

    tracker.addFix(_fix(11, 38.5, accuracy: 100), _start.add(const Duration(seconds: 11)));
    tracker.addFix(_fix(12, 600), _start.add(const Duration(seconds: 12)));

    expect(tracker.distanceM, before);
  });

  test('pauses by itself when the runner stops', () {
    final tracker = RunTracker(startedAt: _start);
    _run(tracker, 0, 20);
    for (var s = 21; s <= 40; s++) {
      tracker.addFix(_fix(s, 70, speed: 0), _start.add(Duration(seconds: s)));
    }

    expect(tracker.autoPaused, isTrue);
    expect(tracker.movingMs, lessThan(30000));
    expect(tracker.activeMs, 40000);
  });

  test('does not count ground covered while paused', () {
    final tracker = RunTracker(startedAt: _start);
    _run(tracker, 0, 10);
    tracker.pause(_start.add(const Duration(seconds: 10)));
    _run(tracker, 11, 100);
    tracker.resume(_start.add(const Duration(seconds: 100)));
    _run(tracker, 101, 110);

    // 35 m before the pause and 31.5 m after it.
    expect(tracker.distanceM, closeTo(66.5, 1));
    expect(tracker.movingMs, 20000);
    expect(tracker.points.last.segment, 1);
  });
}
