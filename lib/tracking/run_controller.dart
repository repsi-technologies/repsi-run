import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/format.dart';
import '../core/ids.dart';
import '../data/app_state.dart';
import '../models/plan.dart';
import '../models/run.dart';
import '../training/stats.dart';
import 'location_source.dart';
import 'run_tracker.dart';
import 'voice_coach.dart';
import 'workout_engine.dart';

enum RunStatus { idle, preparing, ready, running, paused }

RunType runTypeFor(WorkoutType type) => switch (type) {
      WorkoutType.easy || WorkoutType.runWalk => RunType.easy,
      WorkoutType.long => RunType.long,
      WorkoutType.tempo => RunType.tempo,
      WorkoutType.intervals => RunType.intervals,
      WorkoutType.race => RunType.race,
      WorkoutType.strength => RunType.free,
    };

/// Connects GPS, the clock, the voice coach and the screen for the live run.
/// It lives above the screens, so tracking continues while you look elsewhere.
class RunController extends ChangeNotifier {
  RunController(this.app, {LocationSource? location, VoiceCoach? voice})
      : _location = location ?? LocationSource(),
        _voice = voice ?? VoiceCoach();

  final AppState app;
  final LocationSource _location;
  final VoiceCoach _voice;

  RunStatus status = RunStatus.idle;
  RunTracker? tracker;
  WorkoutEngine? engine;
  Workout? workout;
  LocationProblem? problem;
  double? gpsAccuracy;

  StreamSubscription<GpsFix>? _subscription;
  Timer? _timer;
  String _runId = '';
  int _generation = 0;
  int _ticksSinceDraft = 0;
  int _announcedKm = 0;
  bool _wasAutoPaused = false;
  bool _switching = false;

  bool get active => status == RunStatus.running || status == RunStatus.paused;

  bool get hasGpsStream => _subscription != null;

  /// Asks for permission and starts looking for GPS. Call [begin] to start.
  Future<void> prepare({Workout? workout}) async {
    if (status != RunStatus.idle) return;
    final generation = ++_generation;
    this.workout = workout;
    problem = null;
    gpsAccuracy = null;
    status = RunStatus.preparing;
    notifyListeners();

    final issue = await _location.prepare();
    if (generation != _generation) return; // the screen was closed
    if (issue != null) {
      problem = issue;
      status = RunStatus.idle;
      notifyListeners();
      return;
    }
    await _voice.init();
    if (generation != _generation) return;
    _listen();
    notifyListeners();
  }

  void _listen({bool direct = false}) {
    _subscription = _location.fixes(direct: direct).listen(
          _onFix,
          onError: direct ? _onError : (Object _) => unawaited(_useOwnGps()),
        );
  }

  /// Carries on with the phone's own GPS when Google's service fails.
  Future<void> _useOwnGps() async {
    final failed = _subscription;
    if (failed == null || _switching) return;
    _switching = true;
    await failed.cancel();
    _switching = false;
    // The run may have ended or been closed in the meantime.
    if (identical(_subscription, failed)) _listen(direct: true);
  }

  void begin() {
    if (_subscription == null) return;
    if (status != RunStatus.preparing && status != RunStatus.ready) return;
    final settings = app.settings;
    _voice.enabled = settings.voiceCoach;
    _runId = newId();
    tracker = RunTracker(startedAt: DateTime.now(), autoPause: settings.autoPause);
    final steps = workout?.steps ?? const <WorkoutStep>[];
    engine = steps.isEmpty ? null : WorkoutEngine(steps, paceAlerts: settings.paceAlerts);
    _ticksSinceDraft = 0;
    _announcedKm = 0;
    _wasAutoPaused = false;
    status = RunStatus.running;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    if (settings.keepScreenOn) unawaited(WakelockPlus.enable());
    if (engine == null) unawaited(_voice.say('Run started.'));
    _onTick();
  }

  void pause() {
    if (status != RunStatus.running) return;
    tracker?.pause(DateTime.now());
    status = RunStatus.paused;
    unawaited(_voice.say('Paused.'));
    notifyListeners();
  }

  void resume() {
    if (status != RunStatus.paused) return;
    tracker?.resume(DateTime.now());
    _wasAutoPaused = false;
    status = RunStatus.running;
    unawaited(_voice.say('Resumed.'));
    notifyListeners();
  }

  void skipStep() {
    final t = tracker;
    final e = engine;
    if (t == null || e == null || !active) return;
    for (final cue in e.skip(t.distanceM, t.activeMs)) {
      unawaited(_voice.say(cue));
    }
    notifyListeners();
  }

  /// Stops tracking and returns the run so it can be reviewed and saved.
  Future<RunDraft?> finish() async {
    final t = tracker;
    if (t == null || !active) return null;
    _timer?.cancel();
    _timer = null;
    t.tick(DateTime.now());
    final draft = _buildDraft(DateTime.now());
    status = RunStatus.idle;
    unawaited(_voice.say('Run finished. ${formatKm(t.distanceM)} kilometres.'));
    await app.saveDraft(draft);
    await _stopTracking();
    tracker = null;
    engine = null;
    workout = null;
    notifyListeners();
    return draft;
  }

  /// Leaves the run screen before the run has started.
  Future<void> cancel() async {
    if (active || status == RunStatus.idle) return;
    _generation++;
    status = RunStatus.idle;
    workout = null;
    await _stopTracking();
    notifyListeners();
  }

  Future<void> _stopTracking() async {
    _timer?.cancel();
    _timer = null;
    final subscription = _subscription;
    _subscription = null;
    await subscription?.cancel();
    try {
      await WakelockPlus.disable();
    } catch (_) {
      // Nothing to release.
    }
  }

  void _onFix(GpsFix fix) {
    gpsAccuracy = fix.accuracy;
    problem = null;
    if (active) {
      tracker?.addFix(fix, DateTime.now());
    } else if (status == RunStatus.preparing && fix.accuracy <= RunTracker.maxAccuracyM) {
      status = RunStatus.ready;
    }
    notifyListeners();
  }

  void _onError(Object error) {
    problem = const LocationProblem('GPS stopped. Check that location is still on.');
    notifyListeners();
  }

  void _onTick() {
    final t = tracker;
    if (t == null || !active) return;
    t.tick(DateTime.now());

    if (status == RunStatus.running) {
      if (t.autoPaused != _wasAutoPaused) {
        _wasAutoPaused = t.autoPaused;
        unawaited(_voice.say(t.autoPaused ? 'Auto paused.' : 'Resumed.'));
      }
      final e = engine;
      if (e != null) {
        final cues = e.update(
          distanceM: t.distanceM,
          activeMs: t.activeMs,
          currentPaceS: t.currentPaceSecPerKm,
        );
        for (final cue in cues) {
          unawaited(_voice.say(cue));
        }
      }
      final km = t.distanceM ~/ 1000;
      if (km > _announcedKm && t.splits.isNotEmpty) {
        _announcedKm = km;
        if (app.settings.kmAnnouncements) unawaited(_voice.say(_kilometreCue(t, km)));
      }
      _ticksSinceDraft++;
      if (_ticksSinceDraft >= 10) {
        // Saved as you go, so a flat battery does not lose the run.
        _ticksSinceDraft = 0;
        unawaited(app.saveDraft(_buildDraft(DateTime.now())));
      }
    }
    notifyListeners();
  }

  String _kilometreCue(RunTracker t, int km) {
    final split = spokenPace(t.splits.last.paceSecPerKm);
    final average = t.averagePaceSecPerKm;
    final overall = average == null ? '' : ' Average ${spokenPace(average)} per kilometre.';
    return '$km ${km == 1 ? 'kilometre' : 'kilometres'}. Last one $split.$overall';
  }

  RunDraft _buildDraft(DateTime now) {
    final t = tracker!;
    final w = workout;
    final run = Run(
      id: _runId,
      startedAt: t.startedAt.toUtc(),
      movingMs: t.movingMs,
      elapsedMs: now.difference(t.startedAt).inMilliseconds,
      distanceM: t.distanceM,
      elevationGainM: t.elevationGainM,
      calories: t.calories(app.settings.weightKg),
      type: w == null ? RunType.free : runTypeFor(w.type),
      title: w?.title ?? _timeOfDayTitle(t.startedAt),
      workoutId: w?.id,
      splits: t.splitsWithPartial(),
      bestEffortsMs: computeBestEfforts(t.points),
      updatedAt: now.toUtc(),
    );
    return RunDraft(run, List.of(t.points));
  }

  String _timeOfDayTitle(DateTime start) {
    if (start.hour < 12) return 'Morning run';
    if (start.hour < 17) return 'Afternoon run';
    if (start.hour < 21) return 'Evening run';
    return 'Night run';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }
}
