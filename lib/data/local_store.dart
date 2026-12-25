import 'dart:convert';
import 'dart:io';

import '../models/plan.dart';
import '../models/run.dart';
import '../models/settings.dart';

/// Everything is saved on the phone first, as small JSON files, so the app works
/// with no signal. Supabase is the backup copy.
class LocalStore {
  LocalStore(this.root);

  final Directory root;
  Future<void> _queue = Future.value();

  File _file(String name) => File('${root.path}/$name');

  Future<Object?> _read(String name) async {
    await _queue;
    final file = _file(name);
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      // Keep a damaged file for recovery instead of overwriting it later.
      await file.rename('${file.path}.bad');
      return null;
    }
  }

  /// Writes run one at a time, through a temporary file, so a crash cannot
  /// leave half a file behind.
  Future<void> _write(String name, Object? data) {
    final text = jsonEncode(data);
    return _enqueue(() async {
      final file = _file(name);
      await file.parent.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(text, flush: true);
      await temp.rename(file.path);
    });
  }

  Future<void> _delete(String name) => _enqueue(() async {
        final file = _file(name);
        if (await file.exists()) await file.delete();
      });

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<List<Run>> loadRuns() async {
    final data = await _read('runs.json');
    if (data is! List) return [];
    final runs = [for (final item in data) Run.fromJson(Map<String, dynamic>.from(item as Map))];
    runs.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return runs;
  }

  Future<void> saveRuns(List<Run> runs) =>
      _write('runs.json', runs.map((r) => r.toJson()).toList());

  Future<List<TrackPoint>> loadTrack(String runId) async =>
      _points(await _read('tracks/$runId.json'));

  Future<void> saveTrack(String runId, List<TrackPoint> points) =>
      _write('tracks/$runId.json', points.map((p) => p.toJson()).toList());

  Future<void> deleteTrack(String runId) => _delete('tracks/$runId.json');

  /// Runs deleted on the phone that still need deleting in Supabase.
  Future<Set<String>> loadDeletedIds() async {
    final data = await _read('deleted.json');
    return data is List ? data.cast<String>().toSet() : <String>{};
  }

  Future<void> saveDeletedIds(Set<String> ids) => _write('deleted.json', ids.toList());

  Future<AppSettings> loadSettings() async {
    final data = await _read('settings.json');
    if (data is! Map) return const AppSettings();
    return AppSettings.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> saveSettings(AppSettings settings) => _write('settings.json', settings.toJson());

  Future<TrainingPlan?> loadPlan() async {
    final data = await _read('plan.json');
    if (data is! Map) return null;
    return TrainingPlan.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> savePlan(TrainingPlan plan) => _write('plan.json', plan.toJson());

  /// The Strava connection. It holds sign-in tokens, so it is never synced.
  Future<Map<String, dynamic>> loadStrava() async {
    final data = await _read('strava.json');
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  }

  Future<void> saveStrava(Map<String, dynamic> data) => _write('strava.json', data);

  /// The run being recorded, kept so it survives the app being closed.
  Future<RunDraft?> loadDraft() async {
    final data = await _read('draft.json');
    if (data is! Map) return null;
    return RunDraft(
      Run.fromJson(Map<String, dynamic>.from(data['run'] as Map)),
      _points(data['points']),
    );
  }

  Future<void> saveDraft(RunDraft draft) => _write('draft.json', {
        'run': draft.run.toJson(),
        'points': draft.points.map((p) => p.toJson()).toList(),
      });

  Future<void> clearDraft() => _delete('draft.json');

  List<TrackPoint> _points(Object? data) => data is List
      ? [for (final item in data) TrackPoint.fromJson(item as List<dynamic>)]
      : [];
}
