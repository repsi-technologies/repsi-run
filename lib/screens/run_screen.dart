import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/plan.dart';
import '../tracking/run_controller.dart';
import '../tracking/run_tracker.dart';
import '../widgets/brand.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/route_map.dart';
import '../widgets/workout_tile.dart';
import 'run_summary_screen.dart';

/// The live run. Leaving it does not stop a run that has started.
class RunScreen extends StatefulWidget {
  const RunScreen({super.key, this.workout});

  final Workout? workout;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  late final RunController _controller;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _controller = context.read<RunController>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _controller.active) return;
      _controller.prepare(workout: widget.workout);
    });
  }

  @override
  void dispose() {
    // Stops the GPS if the run never started. Deferred because listeners cannot
    // be notified while the screen is being removed.
    Future.microtask(_controller.cancel);
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    final sure = await confirm(
      context,
      title: 'Finish run?',
      message: 'Tracking stops and you can review the run.',
      action: 'Finish',
      cancel: 'Not yet',
    );
    if (!sure || !mounted) return;
    _finishing = true;
    final draft = await _controller.finish();
    _finishing = false;
    if (draft == null || !mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => RunSummaryScreen(draft: draft)),
    );
  }

  String _statusText(RunController c) {
    if (c.status == RunStatus.paused) return 'Paused';
    if (c.status == RunStatus.running && (c.tracker?.autoPaused ?? false)) {
      return 'Auto paused. Start moving to continue.';
    }
    if (c.problem != null) return c.problem!.message;
    final accuracy = c.gpsAccuracy;
    if (accuracy == null) return 'Finding GPS';
    if (accuracy > RunTracker.maxAccuracyM) {
      return 'Weak GPS signal (within ${accuracy.round()} m)';
    }
    return 'Good GPS signal (within ${accuracy.round()} m)';
  }

  List<Widget> _buttons(RunController c) {
    final plain = plainButtonStyle();
    final link = TextButton.styleFrom(foregroundColor: Colors.white);
    final openSettings = c.problem?.openSettings;

    return switch (c.status) {
      RunStatus.running => [
          FilledButton(style: plain, onPressed: c.pause, child: const Text('Pause')),
        ],
      RunStatus.paused => [
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: goButtonStyle(),
                  onPressed: c.resume,
                  child: const Text('Resume'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(style: plain, onPressed: _finish, child: const Text('Finish')),
              ),
            ],
          ),
        ],
      RunStatus.ready => [
          FilledButton(
            style: goButtonStyle(),
            onPressed: c.begin,
            child: Text(c.workout == null ? 'Start run' : 'Start workout'),
          ),
        ],
      RunStatus.preparing => [
          FilledButton(style: goButtonStyle(), onPressed: null, child: const Text('Finding GPS')),
          if (c.hasGpsStream)
            TextButton(
              style: link,
              onPressed: c.begin,
              child: const Text('Start without good GPS'),
            ),
        ],
      RunStatus.idle => [
          if (openSettings != null)
            TextButton(
              style: link,
              onPressed: () => openSettings(),
              child: const Text('Open settings'),
            ),
          FilledButton(
            style: goButtonStyle(),
            onPressed: () => c.prepare(workout: widget.workout),
            child: Text(c.problem == null ? 'Find GPS' : 'Try again'),
          ),
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RunController>();
    final tracker = controller.tracker;
    final workout = controller.active ? controller.workout : widget.workout;

    return Scaffold(
      backgroundColor: panel,
      appBar: AppBar(
        backgroundColor: panel,
        foregroundColor: Colors.white,
        title: Text(workout?.title ?? 'Free run'),
      ),
      body: SafeArea(
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    children: [
                      Center(child: _Status(text: _statusText(controller))),
                      if (!controller.active && workout != null) ...[
                        const SizedBox(height: 12),
                        Text(workout.description, textAlign: TextAlign.center),
                      ],
                      if (controller.engine != null && tracker != null) ...[
                        const SizedBox(height: 12),
                        _StepPanel(controller: controller),
                      ],
                      if (!controller.active) const ExerciseGif(name: 'run'),
                      if (controller.active) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              formatKm(tracker?.distanceM ?? 0),
                              style: numerals(112, color: Colors.white),
                            ),
                          ),
                        ),
                        const Center(child: Text('kilometres')),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            _Figure(label: 'time', value: formatDuration(tracker?.movingMs ?? 0)),
                            _Figure(
                              label: 'pace now',
                              value: formatPace(tracker?.currentPaceSecPerKm),
                            ),
                            _Figure(
                              label: 'average pace',
                              value: formatPace(tracker?.averagePaceSecPerKm),
                            ),
                          ],
                        ),
                      ],
                      if (tracker != null && tracker.points.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 220,
                          child: RouteMap(points: tracker.points, follow: true),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ..._buttons(controller),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// GPS and pause messages, set apart from the numbers.
class _Status extends StatelessWidget {
  const _Status({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0x26FFFFFF), borderRadius: cardRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text, textAlign: TextAlign.center),
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: numerals(34, color: Colors.white)),
          ),
          Text(label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// The current part of a guided workout and what comes next.
class _StepPanel extends StatelessWidget {
  const _StepPanel({required this.controller});

  final RunController controller;

  @override
  Widget build(BuildContext context) {
    final engine = controller.engine!;
    final tracker = controller.tracker!;
    final step = engine.current;
    if (step == null) {
      return const Text(
        'Workout complete. Keep running, or pause to finish.',
        textAlign: TextAlign.center,
      );
    }
    final meters = engine.remainingMeters(tracker.distanceM);
    final seconds = engine.remainingSeconds(tracker.activeMs);
    final pace = stepPace(step);
    final next = engine.next;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: Color(0x26FFFFFF),
        borderRadius: cardRadius,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(step.label, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text(
            meters != null
                ? '${formatKm(meters)} km left'
                : '${formatDuration((seconds ?? 0) * 1000)} left',
            style: numerals(40, color: Colors.white),
          ),
          if (pace != null) Text('Target $pace'),
          if (next != null) Text('Then ${next.label.toLowerCase()}, ${stepLength(next)}'),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: controller.skipStep,
              child: const Text('Skip step'),
            ),
          ),
        ],
      ),
    );
  }
}
