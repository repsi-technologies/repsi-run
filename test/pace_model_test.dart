import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_run/core/format.dart';
import 'package:repsi_run/training/pace_model.dart';

void main() {
  test('ultra times are read as hours and minutes', () {
    expect(parseRaceTime('12:30', hoursFirst: true), 12 * 3600 + 30 * 60);
    expect(parseRaceTime('12:30'), 12 * 60 + 30);
  });

  test('a 19:57 5K is a VDOT of about 50', () {
    expect(PaceModel.vdot(5000, 1197), closeTo(50, 0.2));
  });

  test('predictions invert the VDOT formula', () {
    final vdot = PaceModel.vdot(5000, 1800);
    expect(PaceModel.predictSeconds(vdot, 5000), closeTo(1800, 0.5));
  });

  test('longer races are run at a slower pace', () {
    final vdot = PaceModel.vdot(5000, 1800);
    final fiveK = PaceModel.predictSeconds(vdot, 5000) / 5;
    final tenK = PaceModel.predictSeconds(vdot, 10000) / 10;
    final marathon = PaceModel.predictSeconds(vdot, 42195) / 42.195;
    expect(tenK, greaterThan(fiveK));
    expect(marathon, greaterThan(tenK));
  });

  test('training paces are ordered from fastest to slowest', () {
    for (final minutes in [20, 35, 55]) {
      final p = PaceModel.paces(PaceModel.vdot(5000, minutes * 60.0));
      final ordered = [
        p.repetition,
        p.interval,
        p.threshold,
        p.marathon,
        p.easyFast,
        p.easySlow,
      ];
      for (var i = 1; i < ordered.length; i++) {
        expect(ordered[i], greaterThan(ordered[i - 1]), reason: '5K in $minutes minutes');
      }
    }
  });

  test('race times are read the way a runner types them', () {
    expect(parseRaceTime('25'), 1500);
    expect(parseRaceTime('25:30'), 1530);
    expect(parseRaceTime('4:15', longRace: true), 4 * 3600 + 15 * 60);
    expect(parseRaceTime('1:55:00'), 6900);
    expect(parseRaceTime('soon'), isNull);
  });
}
