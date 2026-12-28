import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// A big number with a short label under it.
class StatBlock extends StatelessWidget {
  const StatBlock({super.key, required this.label, required this.value, this.size = 28});

  final String label;
  final String value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: numerals(size, color: colors.onSurface)),
        Text(label, style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant)),
      ],
    );
  }
}
