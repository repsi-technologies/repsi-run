import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_run/training/strength_library.dart';
import 'package:repsi_run/widgets/brand.dart';

void main() {
  testWidgets('every exercise has a demonstration that plays', (tester) async {
    final names = {
      'run',
      for (final routine in routines.values)
        for (final exercise in routine.exercises) exercise.name,
    };
    await tester.runAsync(() async {
      for (final name in names) {
        final file = File(ExerciseGif.assetFor(name));
        expect(file.existsSync(), isTrue, reason: '${file.path} is missing');
        final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
        expect(codec.frameCount, greaterThan(5), reason: name);
        for (var i = 0; i < codec.frameCount; i++) {
          final frame = await codec.getNextFrame();
          expect(frame.image.width, 480, reason: name);
          frame.image.dispose();
        }
        codec.dispose();
      }
    });
  });
}
