import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/app_state.dart';
import '../models/run.dart';
import '../training/stats.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/open_screen.dart';
import '../widgets/route_map.dart';
import '../widgets/run_form.dart';
import '../widgets/run_sharing.dart';
import '../widgets/run_stats.dart';

class RunDetailScreen extends StatefulWidget {
  const RunDetailScreen({super.key, required this.runId});

  final String runId;

  @override
  State<RunDetailScreen> createState() => _RunDetailScreenState();
}

class _RunDetailScreenState extends State<RunDetailScreen> {
  late final Future<List<TrackPoint>> _points;

  @override
  void initState() {
    super.initState();
    _points = context.read<AppState>().trackFor(widget.runId);
  }

  Future<void> _delete() async {
    final app = context.read<AppState>();
    final sure = await confirm(
      context,
      title: 'Delete this run?',
      message: 'It is removed from this phone and from your backup. This cannot be undone.',
      action: 'Delete',
    );
    if (!sure || !mounted) return;
    Navigator.of(context).pop();
    await app.deleteRun(widget.runId);
  }

  @override
  Widget build(BuildContext context) {
    final matches = context.watch<AppState>().runs.where((r) => r.id == widget.runId);
    if (matches.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This run is no longer here.')),
      );
    }
    final run = matches.first;
    final started = run.startedAt.toLocal();
    final effort = run.effort;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(run.title),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit),
            onPressed: () => openScreen(context, _EditRunScreen(run: run)),
          ),
          IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete), onPressed: _delete),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${formatDate(started)} ${started.year} at '
              '${TimeOfDay.fromDateTime(started).format(context)}, ${run.type.label.toLowerCase()}',
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 240,
              child: FutureBuilder<List<TrackPoint>>(
                future: _points,
                builder: (context, snapshot) {
                  final points = snapshot.data;
                  if (points == null) return const Center(child: CircularProgressIndicator());
                  if (points.length < 2) {
                    return const Center(child: Text('No route was recorded for this run.'));
                  }
                  return RouteMap(points: points);
                },
              ),
            ),
            const SizedBox(height: 16),
            RunStats(run: run),
            const SizedBox(height: 8),
            RunSharing(run: run),
            SplitsTable(splits: run.splits),
            if (run.bestEffortsMs.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Fastest times in this run', style: theme.textTheme.titleMedium),
              for (final key in recordDistances.keys)
                if (run.bestEffortsMs.containsKey(key))
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(recordLabels[key]!),
                    trailing: Text(
                      formatDuration(run.bestEffortsMs[key]!),
                      style: numerals(18),
                    ),
                  ),
            ],
            if (effort != null) ...[
              const SizedBox(height: 16),
              Text('Effort: $effort out of 10'),
            ],
            if (run.notes.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(run.notes),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditRunScreen extends StatelessWidget {
  const _EditRunScreen({required this.run});

  final Run run;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit run')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: RunForm(
          run: run,
          saveLabel: 'Save changes',
          onSave: (updated) async {
            await context.read<AppState>().updateRun(updated);
            if (context.mounted) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}
