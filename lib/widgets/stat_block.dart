import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// A big number with a short label under it.
class StatBlock extends StatelessWidget {
  const StatBlock({super.key, required this.label, required this.value, this.size = 30});

  final String label;
  final String value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: numerals(size, color: color)),
        Text(label, style: TextStyle(fontSize: 13, color: color.withValues(alpha: 0.7))),
      ],
    );
  }
}
