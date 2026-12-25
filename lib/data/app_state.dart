import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/plan.dart';
import '../models/run.dart';
import '../models/settings.dart';
import 'local_store.dart';
import 'sync_service.dart';

/// The app's data: runs, plan and settings. Screens read from here.
class AppState extends ChangeNotifier {
  AppState(this.store, this.remote);

  final LocalStore store;
  final SyncService remote;

  List<Run> runs = [];
  AppSettings settings = const AppSettings();
  TrainingPlan? plan;

  /// An unsaved run found at start-up (the app was closed mid-run). It has
  /// already been added to the history, so nothing can overwrite it.
  Run? recovered;

  /// Called after a finished run is stored.
  VoidCallback? onRunSaved;

  bool syncing = false;
  String? syncMessage;
  bool _syncAgain = false;
  Set<String> _deletedIds = {};

  bool get signedIn => remote.signedIn;

  String? get email => remote.user?.email;

  Future<void> load() async {
    runs = await store.loadRuns();
    settings = await store.loadSettings();
    plan = await store.loadPlan();
    _deletedIds = await store.loadDeletedIds();
    final draft = await store.loadDraft();
    if (draft != null) {
      if (draft.run.distanceM >= 50) {
        await addRun(draft);
        recovered = draft.run;
      } else {
        await store.clearDraft();
      }
    }
    notifyListeners();
  }

  void dismissRecovered() {
    recovered = null;
    notifyListeners();
  }

  // Runs

  Future<void> addRun(RunDraft draft) async {
    await store.saveTrack(draft.run.id, draft.points);
    runs = [
      draft.run,
      for (final r in runs)
        if (r.id != draft.run.id) r,
    ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    await store.saveRuns(runs);
    await store.clearDraft();
    final workoutId = draft.run.workoutId;
    if (workoutId != null) await setWorkoutDone(workoutId, true, runId: draft.run.id);
    notifyListeners();
    unawaited(syncNow());
    onRunSaved?.call();
  }

  Future<void> updateRun(Run run) async {
    final updated = run.copyWith(updatedAt: DateTime.now().toUtc(), synced: false);
    runs = [for (final r in runs) r.id == run.id ? updated : r];
    await store.saveRuns(runs);
    notifyListeners();
    unawaited(syncNow());
  }

  Future<void> deleteRun(String id) async {
    runs = [
      for (final r in runs)
        if (r.id != id) r,
    ];
    _deletedIds.add(id);
    await store.saveDeletedIds(_deletedIds);
    await store.saveRuns(runs);
    await store.deleteTrack(id);
    notifyListeners();
    unawaited(syncNow());
  }

  Future<List<TrackPoint>> trackFor(String id) => store.loadTrack(id);

  Future<void> saveDraft(RunDraft draft) async {
    try {
      await store.saveDraft(draft);
    } catch (e) {
      debugPrint('Could not save the run in progress: $e');
    }
  }

  Future<void> discardDraft() => store.clearDraft();

  // Plan and settings

  Future<void> setPlan(TrainingPlan value) async {
    plan = value;
    notifyListeners();
    await store.savePlan(value);
    unawaited(syncNow());
  }

  Future<void> setWorkoutDone(String workoutId, bool done, {String? runId}) async {
    final current = plan;
    final workout = current?.workoutById(workoutId);
    if (current == null || workout == null) return;
    final updated = workout.copyWith(done: done, runId: runId);
    await setPlan(current.withWorkout(updated, DateTime.now().toUtc()));
  }

  Future<void> updateSettings(AppSettings value) async {
    settings = value.copyWith(updatedAt: DateTime.now().toUtc());
    notifyListeners();
    await store.saveSettings(settings);
    unawaited(syncNow());
  }

  // Account and backup

  Future<void> signIn(String email, String password) async {
    await remote.signIn(email, password);
    notifyListeners();
    await syncNow();
  }

  /// Returns false when the email still has to be confirmed.
  Future<bool> signUp(String email, String password) async {
    final ready = await remote.signUp(email, password);
    notifyListeners();
    if (ready) await syncNow();
    return ready;
  }

  Future<void> signOut() async {
    await remote.signOut();
    syncMessage = null;
    notifyListeners();
  }

  /// Uploads what is new on the phone, then downloads what is missing.
  Future<void> syncNow() async {
    if (!remote.signedIn) return;
    if (syncing) {
      _syncAgain = true;
      return;
    }
    syncing = true;
    syncMessage = null;
    notifyListeners();
    try {
      do {
        _syncAgain = false;
        await _syncRuns();
        await _syncSettings();
        await _syncPlan();
      } while (_syncAgain);
      syncMessage = 'Everything is backed up.';
    } catch (e) {
      syncMessage = 'Backup failed. Your data is safe on this phone. ($e)';
    }
    syncing = false;
    notifyListeners();
  }

  Future<void> _syncRuns() async {
    for (final id in _deletedIds.toList()) {
      await remote.deleteRun(id);
      _deletedIds.remove(id);
      await store.saveDeletedIds(_deletedIds);
    }

    for (final run in runs.where((r) => !r.synced).toList()) {
      await remote.uploadRun(run, await store.loadTrack(run.id));
      // Mark it synced only if it did not change while uploading.
      runs = [
        for (final r in runs)
          r.id == run.id && r.updatedAt == run.updatedAt ? r.copyWith(synced: true) : r,
      ];
      await store.saveRuns(runs);
    }

    for (final theirs in await remote.fetchRuns()) {
      final index = runs.indexWhere((r) => r.id == theirs.id);
      if (index >= 0) {
        final mine = runs[index];
        if (!mine.synced || !theirs.updatedAt.isAfter(mine.updatedAt)) continue;
      }
      final points = await remote.fetchTrack(theirs.id);
      if (_deletedIds.contains(theirs.id)) continue;
      await store.saveTrack(theirs.id, points);
      runs = [
        theirs,
        for (final r in runs)
          if (r.id != theirs.id) r,
      ]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
      await store.saveRuns(runs);
    }
  }

  Future<void> _syncSettings() async {
    final theirs = await remote.fetchDocument('profiles');
    final mine = settings.updatedAt;
    if (theirs != null && (mine == null || theirs.updatedAt.isAfter(mine))) {
      settings = AppSettings.fromJson(theirs.data).copyWith(updatedAt: theirs.updatedAt);
      await store.saveSettings(settings);
    } else if (mine != null && (theirs == null || mine.isAfter(theirs.updatedAt))) {
      await remote.saveDocument('profiles', settings.toJson(), mine);
    }
  }

  Future<void> _syncPlan() async {
    final theirs = await remote.fetchDocument('plans');
    final mine = plan;
    if (theirs != null && (mine == null || theirs.updatedAt.isAfter(mine.updatedAt))) {
      final downloaded = TrainingPlan.fromJson(theirs.data);
      plan = downloaded;
      await store.savePlan(downloaded);
    } else if (mine != null && (theirs == null || mine.updatedAt.isAfter(theirs.updatedAt))) {
      await remote.saveDocument('plans', mine.toJson(), mine.updatedAt);
    }
  }
}
