import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../data/app_state.dart';
import '../models/run.dart';
import 'gpx.dart';

class StravaException implements Exception {
  const StravaException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Connects to Strava and uploads runs. The client secret lives in the Supabase
/// function `strava`, never in the app. Sign-in tokens stay on this phone.
class StravaService extends ChangeNotifier {
  StravaService(this.app, {http.Client? client}) : _client = client ?? http.Client();

  static const _function = '$supabaseUrl/functions/v1/strava';
  static const _timeout = Duration(seconds: 30);

  final AppState app;
  final http.Client _client;
  Map<String, dynamic> _saved = {};
  Map<String, String> _uploaded = {};
  StreamSubscription<Uri>? _links;
  bool _uploading = false;
  bool _emptying = false;
  bool _uploadAgain = false;
  bool _connecting = false;

  /// What happened last, to show in Settings.
  String? message;

  bool get connected => _saved['refresh_token'] != null;

  String? get name => _saved['name'] as String?;

  bool get autoUpload => _saved['auto_upload'] as bool? ?? true;

  bool get busy => _uploading || _connecting;

  /// The Strava activity made from this run, if it was uploaded.
  String? activityId(String runId) => _uploaded[runId];

  Future<void> load() async {
    _saved = await app.store.loadStrava();
    _uploaded = Map<String, String>.from(_saved['uploaded'] as Map? ?? const {});
    notifyListeners();
  }

  /// Listens for the return from Strava's sign-in page and for finished runs.
  void start() {
    app.onRunSaved = () => unawaited(uploadPending());
    _links = AppLinks().uriLinkStream.listen(_onLink, onError: (Object _) {});
    unawaited(uploadPending());
  }

  Future<void> _save() async {
    _saved['uploaded'] = _uploaded;
    await app.store.saveStrava(_saved);
  }

  Future<Map<String, dynamic>> _post(String action, Map<String, String> body) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_function/$action'),
            headers: {'Content-Type': 'application/json', 'apikey': supabasePublishableKey},
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } catch (_) {
      throw const StravaException('Could not reach Strava. Check your connection and try again.');
    }
    if (response.statusCode == 200) return _decode(response.body);
    if (response.statusCode == 400) {
      throw const StravaException('Strava did not accept the sign-in. Connect again.');
    }
    throw const StravaException('Strava is not available right now. Try again later.');
  }

  static Map<String, dynamic> _decode(String body) {
    try {
      final data = jsonDecode(body);
      if (data is Map<String, dynamic>) return data;
    } on FormatException {
      // Reported below.
    }
    throw const StravaException('Strava sent an answer the app does not understand.');
  }

  /// Opens Strava so the runner can allow uploads. [_onLink] finishes the job.
  Future<void> connect() async {
    if (_connecting) return;
    _connecting = true;
    message = null;
    notifyListeners();
    try {
      final http.Response response;
      try {
        response = await _client.get(
          Uri.parse('$_function/config'),
          headers: {'apikey': supabasePublishableKey},
        ).timeout(_timeout);
      } catch (_) {
        throw const StravaException('Could not reach the server. Check your connection.');
      }
      final clientId = response.statusCode == 200 ? _decode(response.body)['client_id'] : null;
      if (clientId == null) {
        throw const StravaException(
          'Uploading to Strava is not switched on yet. Until then, open a run and choose '
          '"Share GPX file", then add the file at strava.com/upload.',
        );
      }
      final random = Random.secure();
      final verifier = base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));
      _saved['verifier'] = verifier;
      await _save();
      final opened = await launchUrl(
        Uri.https('www.strava.com', '/oauth/mobile/authorize', {
          'client_id': '$clientId',
          'redirect_uri': '$_function/callback',
          'response_type': 'code',
          'approval_prompt': 'auto',
          'scope': 'read,activity:write',
          'state': '${sha256.convert(utf8.encode(verifier))}',
        }),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw const StravaException('Could not open Strava.');
    } on StravaException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Could not open Strava.';
    }
    _connecting = false;
    notifyListeners();
  }

  Future<void> _onLink(Uri link) async {
    if (link.scheme != 'repsirun' || link.host != 'strava') return;
    final verifier = _saved['verifier'] as String?;
    if (verifier == null) return; // not started here, or already handled
    _saved.remove('verifier');
    try {
      switch (link.queryParameters['outcome']) {
        case 'ok':
          await _storeTokens(await _post('token', {
            'grant': link.queryParameters['grant'] ?? '',
            'verifier': verifier,
          }));
          // Only runs from now on go up by themselves.
          _saved['since'] = DateTime.now().toUtc().toIso8601String();
          message = 'Connected. New runs go to Strava by themselves.';
        case 'no_upload':
          message = 'Strava was not allowed to receive runs. Connect again and keep the '
              'upload box ticked.';
        default:
          message = 'Strava was not connected.';
      }
    } on StravaException catch (e) {
      message = e.message;
    }
    await _save();
    notifyListeners();
  }

  Future<void> _storeTokens(Map<String, dynamic> tokens) async {
    _saved['access_token'] = tokens['access_token'];
    _saved['refresh_token'] = tokens['refresh_token'];
    _saved['expires_at'] = tokens['expires_at'];
    _saved['name'] = tokens['name'] ?? _saved['name'];
    await _save();
  }

  Future<String> _accessToken() async {
    final refresh = _saved['refresh_token'] as String?;
    if (refresh == null) throw const StravaException('Connect Strava in Settings first.');
    final expires = (_saved['expires_at'] as num? ?? 0).toInt() * 1000;
    if (DateTime.now().millisecondsSinceEpoch > expires - 5 * 60 * 1000) {
      await _storeTokens(await _post('refresh', {'refresh_token': refresh}));
    }
    return _saved['access_token'] as String;
  }

  Future<void> setAutoUpload(bool value) async {
    _saved['auto_upload'] = value;
    // Runs made while it was off stay off Strava unless uploaded by hand.
    if (value) _saved['since'] = DateTime.now().toUtc().toIso8601String();
    await _save();
    notifyListeners();
  }

  Future<void> disconnect() async {
    final refresh = _saved['refresh_token'] as String?;
    String? problem;
    if (refresh != null) {
      try {
        await _post('revoke', {'refresh_token': refresh});
      } on StravaException {
        problem = 'Disconnected on this phone. To be sure, also remove Repsi Run under '
            'My Apps in your Strava settings.';
      }
    }
    _saved = {'auto_upload': autoUpload};
    message = problem;
    await _save();
    notifyListeners();
  }

  /// Uploads finished runs that Strava does not have yet.
  Future<void> uploadPending() async {
    if (!connected || !autoUpload) return;
    if (_emptying) {
      _uploadAgain = true;
      return;
    }
    _emptying = true;
    try {
      do {
        _uploadAgain = false;
        for (final run in app.runs.where(_waiting).toList()) {
          try {
            await upload(run);
          } on StravaException catch (e) {
            message = '${run.title} is not on Strava yet. ${e.message}';
            notifyListeners();
          }
        }
      } while (_uploadAgain);
    } finally {
      _emptying = false;
    }
  }

  /// Finished after Strava was connected, and not sent or refused before.
  bool _waiting(Run run) {
    final since = DateTime.tryParse(_saved['since'] as String? ?? '');
    final finished = run.startedAt.add(Duration(milliseconds: run.elapsedMs));
    return since != null &&
        !finished.isBefore(since) &&
        !_uploaded.containsKey(run.id) &&
        (_saved['refused'] as Map?)?[run.id] == null;
  }

  /// Uploads one run and waits until Strava has made an activity of it.
  Future<void> upload(Run run) async {
    if (_uploading) throw const StravaException('Another upload is running. Try again soon.');
    _uploading = true;
    notifyListeners();
    try {
      final points = await app.trackFor(run.id);
      if (points.length < 2) {
        await _refuse(run.id);
        throw const StravaException('This run has no GPS route, so there is nothing to upload.');
      }
      final token = await _accessToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('https://www.strava.com/api/v3/uploads'),
      )
        ..headers['Authorization'] = 'Bearer $token'
        ..fields.addAll({
          'data_type': 'gpx',
          'sport_type': 'Run',
          'name': run.title,
          'external_id': 'repsi-${run.id}.gpx',
        })
        ..files.add(http.MultipartFile.fromString(
          'file',
          buildGpx(run, points),
          filename: 'repsi-${run.id}.gpx',
        ));
      var state = await _read(await _send(() async =>
          http.Response.fromStream(await _client.send(request).timeout(_timeout))));
      for (var i = 0; i < 15; i++) {
        final activity = state['activity_id'];
        if (activity != null) return await _markUploaded(run.id, '$activity');
        final error = state['error'];
        if (error != null) {
          // Already there, perhaps from an upload whose answer was lost.
          final twin = RegExp(r'duplicate of .*?(\d{5,})').firstMatch('$error');
          if (twin != null) return await _markUploaded(run.id, twin.group(1)!);
          await _refuse(run.id);
          throw const StravaException('Strava could not read this run.');
        }
        await Future<void>.delayed(const Duration(seconds: 2));
        state = await _read(await _send(() => _client.get(
              Uri.parse('https://www.strava.com/api/v3/uploads/${state['id_str'] ?? state['id']}'),
              headers: {'Authorization': 'Bearer $token'},
            ).timeout(_timeout)));
      }
      throw const StravaException('Strava is still working on it. Check again later.');
    } finally {
      _uploading = false;
      notifyListeners();
    }
  }

  Future<http.Response> _send(Future<http.Response> Function() action) async {
    try {
      return await action();
    } catch (_) {
      throw const StravaException('Could not reach Strava. It will be tried again.');
    }
  }

  Future<Map<String, dynamic>> _read(http.Response response) async {
    if (response.statusCode == 200 || response.statusCode == 201) return _decode(response.body);
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const StravaException('Strava no longer allows uploads. Disconnect, then connect again.');
    }
    if (response.statusCode == 429) {
      throw const StravaException('Strava\'s upload limit is reached. It will be tried again.');
    }
    throw StravaException('Strava did not take the run (error ${response.statusCode}).');
  }

  Future<void> _markUploaded(String runId, String activity) async {
    _uploaded[runId] = activity;
    message = 'Uploaded to Strava.';
    await _save();
  }

  /// Remembers a run Strava will never accept, so it is not sent every time.
  Future<void> _refuse(String runId) async {
    _saved['refused'] = {...?(_saved['refused'] as Map?), runId: true};
    await _save();
  }

  @override
  void dispose() {
    unawaited(_links?.cancel());
    _client.close();
    super.dispose();
  }
}
