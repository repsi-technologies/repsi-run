import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:repsi_run/data/app_state.dart';
import 'package:repsi_run/data/local_store.dart';
import 'package:repsi_run/data/sync_service.dart';
import 'package:repsi_run/models/run.dart';
import 'package:repsi_run/strava/gpx.dart';
import 'package:repsi_run/strava/strava_service.dart';

Run _run(String id, {String title = 'Morning run'}) {
  final now = DateTime.now().toUtc();
  return Run(
    id: id,
    startedAt: now.subtract(const Duration(minutes: 5)),
    movingMs: 20000,
    elapsedMs: 20000,
    distanceM: 60,
    elevationGainM: 0,
    calories: 4,
    type: RunType.free,
    title: title,
    updatedAt: now,
  );
}

const _points = [
  TrackPoint(lat: 12.97, lng: 77.59, alt: 900, tMs: 0, distanceM: 0, segment: 0),
  TrackPoint(lat: 12.9701, lng: 77.59, alt: 901, tMs: 4000, distanceM: 11, segment: 0),
  TrackPoint(lat: 12.9702, lng: 77.59, alt: 902, tMs: 8000, distanceM: 22, segment: 1),
];

void main() {
  late Directory folder;
  late AppState app;
  final calls = <String>[];

  setUp(() async {
    calls.clear();
    folder = await Directory.systemTemp.createTemp('strava_test');
    app = AppState(LocalStore(folder), SyncService());
    final past = DateTime.now().toUtc().subtract(const Duration(hours: 1));
    await app.store.saveStrava({
      'access_token': 'old',
      'refresh_token': 'refresh-1',
      'expires_at': 0,
      'since': past.toIso8601String(),
    });
  });
  tearDown(() => folder.delete(recursive: true));

  Future<StravaService> service(http.Response Function() upload) async {
    final strava = StravaService(app, client: MockClient((request) async {
      calls.add('${request.method} ${request.url.path}');
      if (request.url.path.endsWith('/refresh')) {
        expect(jsonDecode(request.body), {'refresh_token': 'refresh-1'});
        final later = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 21600;
        return http.Response(
          jsonEncode({'access_token': 'new', 'refresh_token': 'refresh-2', 'expires_at': later}),
          200,
        );
      }
      expect(request.headers['Authorization'], 'Bearer new');
      return upload();
    }));
    await strava.load();
    return strava;
  }

  test('the GPX file has a time on every point and a segment per pause', () {
    final gpx = buildGpx(_run('a', title: 'Hills & <heat>'), _points);
    expect('<trkpt'.allMatches(gpx), hasLength(3));
    expect('<time>'.allMatches(gpx), hasLength(3));
    expect('<trkseg>'.allMatches(gpx), hasLength(2));
    expect('</trkseg>'.allMatches(gpx), hasLength(2));
    expect(gpx, contains('Hills &amp; &lt;heat&gt;'));
  });

  test('a new run is uploaded once, with a fresh token', () async {
    final strava = await service(
      () => http.Response('{"id": 7, "error": null, "activity_id": 12345678}', 201),
    );
    await app.addRun(RunDraft(_run('run-1'), _points));
    await strava.uploadPending();
    expect(strava.activityId('run-1'), '12345678');
    expect(calls, ['POST /functions/v1/strava/refresh', 'POST /api/v3/uploads']);

    await strava.uploadPending();
    expect(calls, hasLength(2));
    expect((await app.store.loadStrava())['refresh_token'], 'refresh-2');
  });

  test('a run Strava already has counts as uploaded', () async {
    final strava = await service(() => http.Response(
          '{"id": 7, "error": "repsi.gpx duplicate of activity 21234316", "activity_id": null}',
          201,
        ));
    await app.addRun(RunDraft(_run('run-1'), _points));
    await strava.uploadPending();
    expect(strava.activityId('run-1'), '21234316');
  });

  test('a failed upload is kept and tried again', () async {
    var down = true;
    final strava = await service(() => down
        ? http.Response('busy', 503)
        : http.Response('{"id": 7, "error": null, "activity_id": 99999}', 201));
    await app.addRun(RunDraft(_run('run-1'), _points));
    await strava.uploadPending();
    expect(strava.activityId('run-1'), isNull);
    expect(strava.message, contains('not on Strava yet'));
    down = false;
    await strava.uploadPending();
    expect(strava.activityId('run-1'), '99999');
  });
}
