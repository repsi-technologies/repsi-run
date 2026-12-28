import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../models/settings.dart';
import '../training/pace_model.dart';
import '../training/stats.dart';
import '../widgets/brand.dart';
import '../widgets/open_screen.dart';
import '../widgets/stat_block.dart';
import '../widgets/weekly_chart.dart';
import 'run_detail_screen.dart';

/// Distance over time, records, predictions and shoe mileage.
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final runs = app.runs;
    final theme = Theme.of(context);

    if (runs.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Progress')),
        body: const EmptyState(
          text: 'Save your first run to see your distance, records and race predictions.',
        ),
      );
    }

    final today = dateOnly(DateTime.now());
    final monthKm = kmBetween(runs, DateTime(today.year, today.month), addDays(today, 1));
    final totalKm = runs.fold(0.0, (sum, run) => sum + run.distanceM) / 1000;
    final bests = personalBests(runs);
    final vdot = currentVdot(runs, today);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 28, bottom: 8),
          child: Text(text, style: theme.textTheme.titleLarge),
        );
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(child: Text(label)),
              Text(value, style: numerals(20)),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: WeeklyChart(weeks: weeklyTotals(runs, today)),
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 28,
            runSpacing: 16,
            children: [
              StatBlock(label: 'km this month', value: monthKm.toStringAsFixed(1)),
              StatBlock(label: 'km in total', value: totalKm.toStringAsFixed(0)),
              StatBlock(label: 'runs', value: '${runs.length}'),
              StatBlock(label: 'weeks in a row', value: '${weeklyStreak(runs, today)}'),
            ],
          ),
          heading('Personal bests'),
          if (bests.isEmpty) const Text('Run 1 km or more to set your first record.'),
          for (final key in recordDistances.keys)
            if (bests[key] != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(recordLabels[key]!),
                subtitle: Text(formatDate(bests[key]!.startedAt.toLocal())),
                trailing: Text(
                  formatDuration(bests[key]!.bestEffortsMs[key]!),
                  style: numerals(22),
                ),
                onTap: () => openScreen(context, RunDetailScreen(runId: bests[key]!.id)),
              ),
          if (vdot != null) ...[
            heading('Race predictions'),
            for (final goal in GoalDistance.values)
              if (goal != GoalDistance.custom)
                row(
                  goal == GoalDistance.ultra ? '50 km ultra' : goal.label,
                  formatDuration((PaceModel.predictSeconds(vdot, goal.meters) * 1000).round()),
                ),
            Text(
              'Worked out from your strongest run in the last 90 days. If that was an easy '
              'run, you are faster than this. Longer races also need the long runs.',
              style: theme.textTheme.bodySmall,
            ),
            heading('Your training paces (per km)'),
            ..._paces(PaceModel.paces(vdot), row),
          ],
          heading('Shoes'),
          ..._shoes(app.settings, app, theme),
        ],
      ),
    );
  }

  List<Widget> _paces(TrainingPaces paces, Widget Function(String, String) row) => [
        row('Easy', '${formatPace(paces.easyFast)} to ${formatPace(paces.easySlow)}'),
        row('Marathon', formatPace(paces.marathon)),
        row('Tempo', formatPace(paces.threshold)),
        row('Intervals', formatPace(paces.interval)),
      ];

  List<Widget> _shoes(AppSettings settings, AppState app, ThemeData theme) {
    final since = settings.shoeSince;
    if (since == null) {
      return const [Text('Add your shoes in Settings to track how far they have gone.')];
    }
    final km = settings.shoeStartKm +
        kmBetween(app.runs, dateOnly(since.toLocal()), DateTime(2100));
    return [
      Text(settings.shoeName.isEmpty ? 'Current shoes' : settings.shoeName),
      Text('${km.toStringAsFixed(0)} km', style: numerals(28)),
      if (km >= 600)
        Text(
          'Most running shoes wear out somewhere between 500 and 800 km. Check yours.',
          style: TextStyle(color: theme.colorScheme.error),
        ),
    ];
  }
}
