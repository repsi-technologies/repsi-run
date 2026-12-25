import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../models/settings.dart';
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
  final _distance = TextEditingController();
  final _weight = TextEditingController();
  final _height = TextEditingController();

  GoalDistance _goal = GoalDistance.fiveK;
  double _ultraKm = 50;
  Experience _experience = Experience.regular;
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

    final settings = app.settings;
    final height = settings.heightCm;
    if (height != null) {
      _height.text = height.toStringAsFixed(0);
      _weight.text = settings.weightKg.toStringAsFixed(0);
    }
    _experience = settings.experience ?? _experience;

    final existing = app.plan;
    if (existing != null) {
      _goal = existing.goal;
      final km = existing.distanceM / 1000;
      if (_goal == GoalDistance.ultra) _ultraKm = km;
      if (_goal == GoalDistance.custom) _distance.text = _plain(km);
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
    _distance.dispose();
    _weight.dispose();
    _height.dispose();
    super.dispose();
  }

  String get _goalExample => switch (_goal) {
        GoalDistance.fiveK => '29:59',
        GoalDistance.tenK => '59:00',
        GoalDistance.half => '2:10',
        GoalDistance.marathon => '4:30',
        GoalDistance.ultra => '7:30',
        GoalDistance.custom => '1:15:00',
      };

  static String _plain(double km) =>
      km == km.roundToDouble() ? '${km.round()}' : km.toStringAsFixed(1);

  double? _number(TextEditingController field) =>
      double.tryParse(field.text.trim().replaceAll(',', '.'));

  /// Race distance in metres, or null when the runner typed something unusable.
  double? get _meters {
    if (_goal == GoalDistance.ultra) return _ultraKm * 1000;
    if (_goal != GoalDistance.custom) return _goal.meters;
    final km = _number(_distance);
    return km == null || km < 3 || km > 160 ? null : km * 1000;
  }

  /// A sensible number of days for the experience just picked.
  void _pickExperience(Experience value) => setState(() {
        _experience = value;
        _days = switch (value) {
          Experience.beginner => 3,
          Experience.regular => 4,
          Experience.experienced => 5,
        };
      });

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

    final meters = _meters;
    final weight = _number(_weight);
    final height = _number(_height);
    if (meters == null) {
      error = 'Enter a distance between 3 and 160 km.';
    } else if (_weight.text.trim().isNotEmpty &&
        (weight == null || weight < 30 || weight > 250)) {
      error = 'Check your weight. Write it in kilograms, such as 68.';
    } else if (_height.text.trim().isNotEmpty &&
        (height == null || height < 120 || height > 230)) {
      error = 'Check your height. Write it in centimetres, such as 172.';
    }

    if (error == null && _canRun5k) {
      time5k = parseRaceTime(_time5k.text);
      if (time5k == null || time5k < 12 * 60 || time5k > 60 * 60) {
        error = 'Enter your 5K time as minutes:seconds, such as 32:00. '
            'If 5 km takes more than an hour, turn the switch off.';
      }
      final goalText = _goalTime.text.trim();
      if (error == null && goalText.isNotEmpty) {
        goalTime = parseRaceTime(
          goalText,
          longRace: meters! >= 15000,
          hoursFirst: meters > 43000,
        );
        if (goalTime == null ||
            goalTime <= 0 ||
            PaceModel.vdot(meters, goalTime.toDouble()) > 85) {
          error = 'Check the goal time. Write it like $_goalExample.';
        }
      }
      weeklyKm = _number(_weeklyKm) ?? 0;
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

    await app.updateSettings(app.settings.copyWith(
      weightKg: weight,
      heightCm: height,
      experience: _experience,
    ));
    final plan = generatePlan(PlanRequest(
      goal: _goal,
      distanceM: meters,
      experience: _experience,
      weightKg: weight,
      heightCm: height,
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
            Wrap(
              spacing: 8,
              children: [
                for (final goal in GoalDistance.values)
                  ChoiceChip(
                    label: Text(switch (goal) {
                      GoalDistance.half => 'Half marathon (21K)',
                      GoalDistance.marathon => 'Full marathon (42K)',
                      _ => goal.label,
                    }),
                    selected: _goal == goal,
                    onSelected: (_) => setState(() => _goal = goal),
                  ),
              ],
            ),
            if (_goal == GoalDistance.ultra) ...[
              heading('How long is the ultra?'),
              Wrap(
                spacing: 8,
                children: [
                  for (final km in const [50.0, 80.0, 100.0])
                    ChoiceChip(
                      label: Text('${km.round()} km'),
                      selected: _ultraKm == km,
                      onSelected: (_) => setState(() => _ultraKm = km),
                    ),
                ],
              ),
            ],
            if (_goal == GoalDistance.custom) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _distance,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Distance in kilometres',
                  hintText: '15',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            heading('About you'),
            for (final level in Experience.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  _experience == level ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                ),
                title: Text(level.label),
                subtitle: Text(level.description),
                selected: _experience == level,
                onTap: () => _pickExperience(level),
              ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _weight,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Weight (kg)',
                      hintText: '68',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _height,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Height (cm)',
                      hintText: '172',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Weight and height are optional. They set how gently the plan starts and count calories.',
              style: theme.textTheme.bodySmall,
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
