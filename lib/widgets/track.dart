import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Repsi's running track: a lane that fills as something real progresses.
/// Fills once when it appears, or at once when animations are turned off.
class Track extends StatelessWidget {
  const Track({super.key, required this.progress, required this.lane, this.width = 112});

  /// From 0 to 1.
  final double progress;

  /// The colour of the part still to go.
  final Color lane;
  final double width;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0).toDouble()),
        duration: still ? Duration.zero : const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) => CustomPaint(
          size: Size(width, width * 0.62),
          painter: _TrackPainter(value, lane),
        ),
      ),
    );
  }
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter(this.progress, this.lane);

  final double progress;
  final Color lane;

  /// One lap from the bottom left, along the home straight first.
  Path _lap(Size size, double inset) {
    final r = size.height / 2 - inset;
    final left = size.height / 2;
    final right = size.width - size.height / 2;
    final middle = size.height / 2;
    return Path()
      ..moveTo(left, middle + r)
      ..lineTo(right, middle + r)
      ..arcTo(Rect.fromCircle(center: Offset(right, middle), radius: r), math.pi / 2, -math.pi, false)
      ..lineTo(left, middle - r)
      ..arcTo(Rect.fromCircle(center: Offset(left, middle), radius: r), -math.pi / 2, -math.pi, false);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.height * 0.15;
    final outer = _lap(size, stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke
      ..color = lane;
    canvas.drawPath(outer, paint);
    canvas.drawPath(_lap(size, stroke * 1.75), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke / 4
      ..color = lane);
    if (progress <= 0) return;
    for (final metric in outer.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * progress), paint..color = accent);
    }
  }

  @override
  bool shouldRepaint(_TrackPainter old) => old.progress != progress || old.lane != lane;
}
