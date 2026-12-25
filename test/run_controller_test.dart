import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_run/data/app_state.dart';
import 'package:repsi_run/data/local_store.dart';
import 'package:repsi_run/data/sync_service.dart';
import 'package:repsi_run/tracking/location_source.dart';
import 'package:repsi_run/tracking/run_controller.dart';
import 'package:repsi_run/tracking/run_tracker.dart';
import 'package:repsi_run/tracking/voice_coach.dart';

class _Location extends LocationSource {
  _Location({this.ownGpsWorks = true});

  final bool ownGpsWorks;
  final asked = <bool>[];

  @override
  Future<LocationProblem?> prepare() async => null;

  @override
  Stream<GpsFix> fixes({bool direct = false}) {
    asked.add(direct);
    final stream = StreamController<GpsFix>();
    if (direct && ownGpsWorks) {
      stream.add(GpsFix(
        lat: 12.97,
        lng: 77.59,
        alt: 900,
        accuracy: 5,
        speed: 3,
        time: DateTime.now(),
      ));
    } else {
      stream.addError(Exception('refused'));
    }
    return stream.stream;
  }
}

class _Silent extends VoiceCoach {
  @override
  Future<void> init() async {}

  @override
  Future<void> say(String text) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<RunController> prepared(_Location location) async {
    final folder = Directory.systemTemp.createTempSync('repsi');
    addTearDown(() => folder.deleteSync(recursive: true));
    final app = AppState(LocalStore(folder), SyncService());
    final controller = RunController(app, location: location, voice: _Silent());
    await controller.prepare();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return controller;
  }

  test('uses the phone\'s own GPS when Google\'s location service refuses', () async {
    final location = _Location();
    final controller = await prepared(location);
    expect(location.asked, [false, true]);
    expect(controller.status, RunStatus.ready);
    expect(controller.problem, isNull);
    await controller.cancel();
  });

  test('says so when no GPS works, and does not keep retrying', () async {
    final location = _Location(ownGpsWorks: false);
    final controller = await prepared(location);
    expect(location.asked, [false, true]);
    expect(controller.status, RunStatus.preparing);
    expect(controller.problem, isNotNull);
    await controller.cancel();
  });
}
