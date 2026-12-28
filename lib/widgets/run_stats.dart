import 'dart:math' as math;

import 'package:material_ui/material_ui.dart' hide Split;

import '../core/format.dart';
import '../core/theme.dart';
import '../models/run.dart';
import 'stat_block.dart';

class RunStats extends StatelessWidget {
  const RunStats({super.key, required this.run});

  final Run run;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StatBlock(label: 'kilometres', value: formatKm(run.distanceM), size: 56),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: StatBlock(label: 'moving time', value: formatDuration(run.movingMs)),
                ),
                Expanded(
                  child: StatBlock(label: 'pace per km', value: formatPace(run.avgPaceSecPerKm)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: StatBlock(
                    label: 'metres climbed',
                    value: '${run.elevationGainM.round()}',
                  ),
                ),
                Expanded(child: StatBlock(label: 'calories', value: '${run.calories}')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One row per kilometre. A longer bar means a faster kilometre.
class SplitsTable extends StatelessWidget {
  const SplitsTable({super.key, required this.splits});

  final List<Split> splits;

  @override
  Widget build(BuildContext context) {
    if (splits.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final fastest = splits.map((s) => s.paceSecPerKm).reduce((a, b) => math.min(a, b));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text('Splits', style: theme.textTheme.titleLarge),
        ),
        for (final split in splits)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(
                    split.distanceM >= 999 ? '${split.km} km' : '${formatKm(split.distanceM)} km',
                  ),
                ),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: split.paceSecPerKm > 0
                          ? math.min(1.0, fastest / split.paceSecPerKm)
                          : 0.0,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: Text(
                    formatPace(split.paceSecPerKm),
                    textAlign: TextAlign.end,
                    style: numerals(16),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
