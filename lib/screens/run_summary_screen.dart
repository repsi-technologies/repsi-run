import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../models/run.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/route_map.dart';
import '../widgets/run_form.dart';
import '../widgets/run_stats.dart';

/// Shown after finishing: review the run, then save or discard it.
class RunSummaryScreen extends StatelessWidget {
  const RunSummaryScreen({super.key, required this.draft});

  final RunDraft draft;

  Future<void> _discard(BuildContext context) async {
    final app = context.read<AppState>();
    final sure = await confirm(
      context,
      title: 'Discard this run?',
      message: 'It will not be saved. This cannot be undone.',
      action: 'Discard',
    );
    if (!sure || !context.mounted) return;
    await app.discardDraft();
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Save or discard the run first.')),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Run finished'),
          automaticallyImplyLeading: false,
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (draft.points.length > 1) ...[
                SizedBox(height: 220, child: RouteMap(points: draft.points)),
                const SizedBox(height: 16),
              ],
              RunStats(run: draft.run),
              SplitsTable(splits: draft.run.splits),
              const SizedBox(height: 24),
              RunForm(
                run: draft.run,
                saveLabel: 'Save run',
                onSave: (run) async {
                  await context.read<AppState>().addRun(RunDraft(run, draft.points));
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
              TextButton(onPressed: () => _discard(context), child: const Text('Discard')),
            ],
          ),
        ),
      ),
    );
  }
}
