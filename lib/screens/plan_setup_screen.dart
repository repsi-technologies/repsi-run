import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../training/pace_model.dart';
import '../training/plan_generator.dart';
import '../training/stats.dart';
import '../widgets/confirm_dialog.dart';

/// A few questions, then a plan.
class PlanSetupScreen extends StatefulWidget {
  const PlanSetupScreen({super.key});

  @override
  State<PlanSetupScreen> createState() => _PlanSetupScreenState();
}

class _PlanSetupScreenState extends State<PlanSetupScreen> {
  final _time5k = TextEditingController();
  final _goalTime = TextEditingController();
  final _weeklyKm = TextEditingController();

  GoalDistance _goal = GoalDistance.fiveK;
  bool _canRun5k = true;
  int _days = 4;
  int _longDay = DateTime.sunday;
  DateTime? _raceDate;
  String? _error;
  String? _estimate;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final today = dateOnly(DateTime.now());

    final existing = app.plan;
    if (existing != null) {
      _goal = existing.goal;
      _days = existing.daysPerWeek.clamp(3, 6).toInt();
    }
    final weekly = kmBetween(app.runs, addDays(today, -28), addDays(today, 1)) / 4;
    if (weekly >= 1) _weeklyKm.text = '${weekly.round()}';
    final vdot = currentVdot(app.runs, today);
    if (vdot != null) {
      _estimate = formatDuration((PaceModel.predictSeconds(vdot, 5000) * 1000).round());
    }
  }

  @override
  void dispose() {
    _time5k.dispose();
    _goalTime.dispose();
    _weeklyKm.dispose();
    super.dispose();
  }

  String get _goalExample => switch (_goal) {
        GoalDistance.fiveK => '29:59',
        GoalDistance.tenK => '59:00',
        GoalDistance.half => '2:10',
        GoalDistance.marathon => '4:30',
      };

  Future<void> _pickRaceDate() async {
    final today = dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _raceDate ?? addDays(today, 56),
      firstDate: addDays(today, 7),
      lastDate: addDays(today, 365),
    );
    if (picked != null && mounted) setState(() => _raceDate = picked);
  }

  Future<void> _create() async {
    int? time5k;
    int? goalTime;
    var weeklyKm = 0.0;
    String? error;

    if (_canRun5k) {
      time5k = parseRaceTime(_time5k.text);
      if (time5k == null || time5k < 12 * 60 || time5k > 60 * 60) {
        error = 'Enter your 5K time as minutes:seconds, such as 32:00. '
            'If 5 km takes more than an hour, turn the switch off.';
      }
      final goalText = _goalTime.text.trim();
      if (error == null && goalText.isNotEmpty) {
        goalTime = parseRaceTime(
          goalText,
          longRace: _goal == GoalDistance.half || _goal == GoalDistance.marathon,
        );
        if (goalTime == null ||
            goalTime <= 0 ||
            PaceModel.vdot(_goal.meters, goalTime.toDouble()) > 85) {
          error = 'Check the goal time. Write it like $_goalExample.';
        }
      }
      weeklyKm = double.tryParse(_weeklyKm.text.trim().replaceAll(',', '.')) ?? 0;
    }
    setState(() => _error = error);
    if (error != null) return;

    final app = context.read<AppState>();
    if (app.plan != null) {
      final sure = await confirm(
        context,
        title: 'Replace your plan?',
        message: 'Your runs are kept. The ticks on the old plan are lost.',
        action: 'Replace',
      );
      if (!sure || !mounted) return;
    }

    final plan = generatePlan(PlanRequest(
      goal: _goal,
      startDate: DateTime.now(),
      daysPerWeek: _days,
      longRunWeekday: _longDay,
      goalTimeS: goalTime,
      current5kTimeS: time5k,
      raceDate: _canRun5k ? _raceDate : null,
      currentWeeklyKm: weeklyKm.clamp(0, 250).toDouble(),
    ));
    await app.setPlan(plan);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final raceDate = _raceDate;
    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(text, style: theme.textTheme.titleMedium),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('New plan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            heading('What are you training for?'),
            SegmentedButton<GoalDistance>(
              segments: const [
                ButtonSegment(value: GoalDistance.fiveK, label: Text('5K')),
                ButtonSegment(value: GoalDistance.tenK, label: Text('10K')),
                ButtonSegment(value: GoalDistance.half, label: Text('Half')),
                ButtonSegment(value: GoalDistance.marathon, label: Text('Full')),
              ],
              selected: {_goal},
              onSelectionChanged: (value) => setState(() => _goal = value.first),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('I can run 5 km without stopping'),
              value: _canRun5k,
              onChanged: (value) => setState(() => _canRun5k = value),
            ),
            if (!_canRun5k)
              const Text(
                'You get a 9 week run and walk plan that builds up to your first 5 km, '
                'with 3 runs a week.',
              ),
            if (_canRun5k) ...[
              TextField(
                controller: _time5k,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                  labelText: 'Your 5K time today (minutes:seconds)',
                  hintText: '32:00',
                  helperText: _estimate == null
                      ? 'A recent time or an honest guess.'
                      : 'Your recent runs suggest $_estimate or faster.',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _goalTime,
                keyboardType: TextInputType.datetime,
                decoration: InputDecoration(
                  labelText: 'Goal time (optional)',
                  hintText: _goalExample,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _weeklyKm,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Kilometres you run in a normal week',
                  hintText: '10',
                  border: OutlineInputBorder(),
                ),
              ),
              heading('Running days a week'),
              Wrap(
                spacing: 8,
                children: [
                  for (var days = 3; days <= 6; days++)
                    ChoiceChip(
                      label: Text('$days days'),
                      selected: _days == days,
                      onSelected: (_) => setState(() => _days = days),
                    ),
                ],
              ),
            ],
            heading('Long run day'),
            Wrap(
              spacing: 8,
              children: [
                for (var day = 1; day <= 7; day++)
                  ChoiceChip(
                    label: Text(weekdayNames[day - 1]),
                    selected: _longDay == day,
                    onSelected: (_) => setState(() => _longDay = day),
                  ),
              ],
            ),
            if (_canRun5k) ...[
              heading('Race date (optional)'),
              OutlinedButton.icon(
                onPressed: _pickRaceDate,
                icon: const Icon(Icons.event),
                label: Text(
                  raceDate == null ? 'Choose a date' : '${formatDate(raceDate)} ${raceDate.year}',
                ),
              ),
              if (raceDate != null)
                TextButton(
                  onPressed: () => setState(() => _raceDate = null),
                  child: const Text('Remove date'),
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton(onPressed: _create, child: const Text('Create plan')),
          ],
        ),
      ),
    );
  }
}
