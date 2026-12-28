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
              const Card(color: panel, child: ExerciseGif(name: 'run')),
              const SizedBox(height: 20),
              Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      );
}
