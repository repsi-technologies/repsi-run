import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_run/models/plan.dart';
import 'package:repsi_run/tracking/workout_engine.dart';

const _steps = [
  WorkoutStep(kind: StepKind.warmup, label: 'Warm up', durationS: 60),
  WorkoutStep(
    kind: StepKind.run,
    label: 'Rep 1 of 1',
    distanceM: 400,
    paceFastS: 240,
    paceSlowS: 260,
  ),
  WorkoutStep(kind: StepKind.recover, label: 'Easy jog', durationS: 30),
];

void main() {
  test('walks through the steps and coaches pace', () {
    final engine = WorkoutEngine(_steps);

    expect(engine.update(distanceM: 0, activeMs: 0).single, startsWith('Warm up'));
    expect(engine.update(distanceM: 100, activeMs: 60000).first, startsWith('Rep 1 of 1'));
    expect(engine.remainingMeters(100), 400);

    expect(
      engine.update(distanceM: 200, activeMs: 85000, currentPaceS: 200),
      contains('Ease off. You are faster than target.'),
    );

    expect(engine.update(distanceM: 500, activeMs: 120000).first, startsWith('Easy jog'));
    expect(
      engine.update(distanceM: 520, activeMs: 150000),
      contains('Workout complete. Great work.'),
    );
    expect(engine.finished, isTrue);
  });

  test('a step can be skipped', () {
    final engine = WorkoutEngine(_steps);
    engine.update(distanceM: 0, activeMs: 0);

    expect(engine.skip(50, 10000).single, startsWith('Rep 1 of 1'));
    expect(engine.current!.label, 'Rep 1 of 1');
    expect(engine.next!.label, 'Easy jog');
  });
}
