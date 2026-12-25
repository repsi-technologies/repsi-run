import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/run.dart';

/// A one-per-runner record: the settings or the training plan.
class RemoteDocument {
  const RemoteDocument(this.data, this.updatedAt);

  final Map<String, dynamic> data;
  final DateTime updatedAt;
}

/// Talks to Supabase. Row level security limits every query to your own rows.
class SyncService {
  SupabaseClient get _client => Supabase.instance.client;

  User? get user {
    try {
      return _client.auth.currentUser;
    } catch (_) {
      return null; // Supabase not initialised, as in tests
    }
  }

  bool get signedIn => user != null;

  Future<void> signIn(String email, String password) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  /// Returns false when the email still has to be confirmed.
  Future<bool> signUp(String email, String password) async {
    final response = await _client.auth.signUp(email: email, password: password);
    return response.session != null;
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<void> uploadRun(Run run, List<TrackPoint> points) async {
    await _client.from('runs').upsert(run.toRow());
    await _client.from('run_tracks').upsert({
      'run_id': run.id,
      'points': points.map((p) => p.toJson()).toList(),
    });
  }

  Future<void> deleteRun(String id) async {
    await _client.from('runs').delete().eq('id', id);
  }

  Future<List<Run>> fetchRuns() async {
    final rows = await _client.from('runs').select().order('started_at', ascending: false);
    return [for (final row in rows) Run.fromJson(row, synced: true)];
  }

  Future<List<TrackPoint>> fetchTrack(String runId) async {
    final row =
        await _client.from('run_tracks').select('points').eq('run_id', runId).maybeSingle();
    final points = row?['points'] as List<dynamic>? ?? const [];
    return [for (final p in points) TrackPoint.fromJson(p as List<dynamic>)];
  }

  /// [table] is `profiles` or `plans`.
  Future<RemoteDocument?> fetchDocument(String table) async {
    final row = await _client.from(table).select('data, updated_at').maybeSingle();
    if (row == null) return null;
    return RemoteDocument(
      Map<String, dynamic>.from(row['data'] as Map),
      DateTime.parse(row['updated_at'] as String).toUtc(),
    );
  }

  Future<void> saveDocument(String table, Map<String, dynamic> data, DateTime updatedAt) async {
    await _client.from(table).upsert({
      'user_id': user!.id,
      'data': data,
      'updated_at': updatedAt.toUtc().toIso8601String(),
    });
  }
}
