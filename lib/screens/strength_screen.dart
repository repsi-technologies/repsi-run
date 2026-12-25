import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/app_state.dart';
import '../training/strength_library.dart';

/// Tick off each set; a rest timer starts by itself.
class StrengthScreen extends StatefulWidget {
  const StrengthScreen({super.key, required this.workoutId});

  final String workoutId;

  @override
  State<StrengthScreen> createState() => _StrengthScreenState();
}

class _StrengthScreenState extends State<StrengthScreen> {
  final Set<String> _done = {};
  Timer? _timer;
  int _rest = 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toggle(String key, int restS) {
    setState(() {
      if (!_done.remove(key)) {
        _done.add(key);
        _startRest(restS);
      }
    });
  }

  void _startRest(int seconds) {
    _timer?.cancel();
    _rest = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _rest--);
      if (_rest <= 0) {
        timer.cancel();
        HapticFeedback.vibrate();
      }
    });
  }

  void _skipRest() {
    _timer?.cancel();
    setState(() => _rest = 0);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final workout = app.plan?.workoutById(widget.workoutId);
    final routine = routines[workout?.routineId];
    if (workout == null || routine == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('This session is no longer in your plan.')),
      );
    }
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(routine.title)),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (var i = 0; i < routine.exercises.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(routine.exercises[i].name, style: theme.textTheme.titleMedium),
                    Text('${routine.exercises[i].sets} x ${routine.exercises[i].reps}'),
                    Text(routine.exercises[i].cue, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (var set = 0; set < routine.exercises[i].sets; set++)
                          FilterChip(
                            label: Text('Set ${set + 1}'),
                            selected: _done.contains('$i-$set'),
                            onSelected: (_) => _toggle('$i-$set', routine.exercises[i].restS),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_rest > 0)
                Row(
                  children: [
                    Expanded(child: Text('Rest $_rest s', style: theme.textTheme.headlineSmall)),
                    TextButton(onPressed: _skipRest, child: const Text('Skip rest')),
                  ],
                ),
              FilledButton(
                onPressed: () async {
                  await app.setWorkoutDone(workout.id, true);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Finish session'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
