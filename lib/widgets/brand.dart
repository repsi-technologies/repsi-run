import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// The Repsi wordmark, white on dark and black on light.
class RepsiLogo extends StatelessWidget {
  const RepsiLogo({super.key, this.height = 40, this.onDark});

  final double height;

  /// What it sits on. Follows the theme when null.
  final bool? onDark;

  @override
  Widget build(BuildContext context) {
    final dark = onDark ?? Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      dark ? 'assets/logos/repsi-white.png' : 'assets/logos/repsi-black.png',
      height: height,
      semanticLabel: 'Repsi',
    );
  }
}

/// The slanted block from the logo, leaning at the same angle.
class Slash extends StatelessWidget {
  const Slash({super.key, required this.fill, this.border, this.height = 32});

  final Color? fill;
  final Color? border;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(double.infinity, height),
        painter: _SlashPainter(fill, border),
      );
}

class _SlashPainter extends CustomPainter {
  const _SlashPainter(this.fill, this.border);

  final Color? fill;
  final Color? border;

  @override
  void paint(Canvas canvas, Size size) {
    final lean = size.height * 0.8;
    if (size.width <= lean) return;
    final path = Path()
      ..moveTo(1, 1)
      ..lineTo(size.width - lean, 1)
      ..lineTo(size.width - 1, size.height - 1)
      ..lineTo(lean, size.height - 1)
      ..close();
    if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
    if (border != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = border!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_SlashPainter old) => old.fill != fill || old.border != border;
}

/// A looping demonstration of an exercise. It holds still when the phone is set
/// to remove animations.
class ExerciseGif extends StatelessWidget {
  const ExerciseGif({super.key, required this.name, this.width});

  final String name;
  final double? width;

  static String assetFor(String name) =>
      'assets/exercises/${name.toLowerCase().replaceAll(' ', '-')}.gif';

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: 1.6,
          child: Image.asset(
            assetFor(name),
            fit: BoxFit.cover,
            excludeFromSemantics: true,
            gaplessPlayback: true,
          ),
        ),
      );
}

/// Fills a tab that has nothing to show yet.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Card(margin: EdgeInsets.zero, color: ink, child: ExerciseGif(name: 'run')),
              const SizedBox(height: 20),
              Text(text, textAlign: TextAlign.center),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      );
}
