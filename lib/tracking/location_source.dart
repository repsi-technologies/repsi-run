import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import 'run_tracker.dart';

/// Why location cannot be used, and how the runner can fix it.
class LocationProblem {
  const LocationProblem(this.message, {this.openSettings});

  final String message;
  final Future<bool> Function()? openSettings;
}

/// The only file that talks to the phone's GPS.
class LocationSource {
  /// Returns null when tracking can start.
  Future<LocationProblem?> prepare() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationProblem(
        'Location is off. Turn on GPS, then try again.',
        openSettings: () => Geolocator.openLocationSettings(),
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationProblem(
        'Location access is blocked. Allow it in the app settings.',
        openSettings: () => Geolocator.openAppSettings(),
      );
    }
    if (permission == LocationPermission.denied) {
      return const LocationProblem('Repsi Run needs your location to measure the run.');
    }
    try {
      // For the "tracking your run" notification on Android 13 and later.
      await Permission.notification.request();
    } catch (_) {
      // Tracking works without it.
    }
    return null;
  }

  /// One fix a second. The foreground service keeps it going with the screen off.
  ///
  /// Google's location service can refuse, for example when its accuracy setting
  /// is off. [direct] skips it and uses the phone's own GPS.
  Stream<GpsFix> fixes({bool direct = false}) {
    final settings = AndroidSettings(
      accuracy: LocationAccuracy.best,
      forceLocationManager: direct,
      distanceFilter: 0,
      intervalDuration: const Duration(seconds: 1),
      foregroundNotificationConfig: const ForegroundNotificationConfig(
        notificationTitle: 'Repsi Run is tracking',
        notificationText: 'GPS is on for your run.',
        notificationIcon: AndroidResource(name: 'ic_stat_run', defType: 'drawable'),
        enableWakeLock: true,
        setOngoing: true,
      ),
    );
    return Geolocator.getPositionStream(locationSettings: settings).map(
      (p) => GpsFix(
        lat: p.latitude,
        lng: p.longitude,
        alt: p.altitude,
        accuracy: p.accuracy,
        speed: p.speed,
        time: p.timestamp,
      ),
    );
  }
}
