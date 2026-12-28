import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/run.dart';
import '../training/stats.dart';
import '../widgets/brand.dart';
import '../widgets/open_screen.dart';
import 'run_detail_screen.dart';

/// Every saved run, newest first, grouped by month.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final runs = context.watch<AppState>().runs;

    // A DateTime entry is a month heading; a Run entry is a row.
    final items = <Object>[];
    DateTime? month;
    for (final run in runs) {
      final day = run.startedAt.toLocal();
      if (month == null || day.year != month.year || day.month != month.month) {
        month = DateTime(day.year, day.month);
        items.add(month);
      }
      items.add(run);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: runs.isEmpty
          ? const EmptyState(text: 'Your runs show up here. Start one from the Today tab.')
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                if (item is DateTime) return _MonthHeading(month: item, runs: runs);
                final run = item as Run;
                return ListTile(
                  leading: const _RunIcon(),
                  title: Text(run.title, style: Theme.of(context).textTheme.titleMedium),
                  subtitle: Text(
                    '${formatDate(run.startedAt.toLocal())}, ${formatKm(run.distanceM)} km '
                    'in ${formatDuration(run.movingMs)}',
                  ),
                  trailing: Text(formatPace(run.avgPaceSecPerKm), style: numerals(20)),
                  onTap: () => openScreen(context, RunDetailScreen(runId: run.id)),
                );
              },
            ),
    );
  }
}

class _RunIcon extends StatelessWidget {
  const _RunIcon();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(color: colors.primaryContainer, borderRadius: tileRadius),
      child: Icon(Icons.directions_run, color: colors.onPrimaryContainer),
    );
  }
}

class _MonthHeading extends StatelessWidget {
  const _MonthHeading({required this.month, required this.runs});

  final DateTime month;
  final List<Run> runs;

  @override
  Widget build(BuildContext context) {
    final km = kmBetween(runs, month, DateTime(month.year, month.month + 1));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        '${monthNames[month.month - 1]} ${month.year}, ${km.toStringAsFixed(1)} km',
        style: Theme.of(context).textTheme.titleLarge,
      ),
    );
  }
}
