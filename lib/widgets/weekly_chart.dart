import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../training/stats.dart';

/// Distance per week. Tap a bar to read its value.
class WeeklyChart extends StatefulWidget {
  const WeeklyChart({super.key, required this.weeks});

  final List<WeekTotal> weeks;

  @override
  State<WeeklyChart> createState() => _WeeklyChartState();
}

class _WeeklyChartState extends State<WeeklyChart> {
  static const double _height = 120;
  int? _selected;

  String _day(DateTime d) => '${d.day} ${monthNames[d.month - 1]}';

  @override
  Widget build(BuildContext context) {
    final weeks = widget.weeks;
    if (weeks.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final maxKm = weeks.fold(1.0, (double m, w) => math.max(m, w.km));
    final selected = math.min(_selected ?? weeks.length - 1, weeks.length - 1);
    final week = weeks[selected];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('${week.km.toStringAsFixed(1)} km', style: numerals(32)),
            const SizedBox(width: 8),
            Expanded(child: Text('week of ${_day(week.weekStart)}')),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < weeks.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    label:
                        'Week of ${_day(weeks[i].weekStart)}, ${weeks[i].km.toStringAsFixed(1)} kilometres',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selected = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            height: math.max(2.0, _height * weeks[i].km / maxKm),
                            decoration: BoxDecoration(
                              color: i == selected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primaryContainer,
                              borderRadius:
                                  const BorderRadius.vertical(top: Radius.circular(8)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: theme.colorScheme.outlineVariant),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(_day(weeks.first.weekStart), style: theme.textTheme.bodySmall),
            Text(_day(weeks.last.weekStart), style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}
