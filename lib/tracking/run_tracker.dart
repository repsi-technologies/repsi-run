import 'dart:math' as math;

import '../core/geo.dart';
import '../models/run.dart';

/// A raw position from the phone.
class GpsFix {
  const GpsFix({
    required this.lat,
    required this.lng,
    required this.time,
    this.alt = 0,
    this.accuracy = 0,
    this.speed,
  });

  final double lat;
  final double lng;
  final double alt;

  /// Estimated error radius in metres.
  final double accuracy;

  /// Metres per second as measured by the GPS chip, if available.
  final double? speed;
  final DateTime time;
}

class _Sample {
  const _Sample(this.ms, this.distanceM);

  final int ms;
  final double distanceM;
}

/// Turns GPS fixes into distance, time, pace, splits and climb.
///
/// It has no Flutter or plugin dependencies, so every rule here can be tested.
/// The caller passes the current time in, and calls [tick] about once a second.
class RunTracker {
  RunTracker({required this.startedAt, this.autoPause = true}) : _lastTick = startedAt;

  /// Fixes less accurate than this are ignored.
  static const maxAccuracyM = 30.0;

  /// A jump implying more than this speed is treated as a GPS error.
  static const maxSpeedMps = 9.0;

  final DateTime startedAt;
  final bool autoPause;

  double distanceM = 0;

  /// Time spent moving (no manual or automatic pauses). Used for pace.
  int movingMs = 0;

  /// Time excluding manual pauses only. Used to time workout steps, so standing
  /// still during a recovery still counts down.
  int activeMs = 0;
  double elevationGainM = 0;
  bool userPaused = false;
  bool autoPaused = false;
  final List<TrackPoint> points = [];
  final List<Split> splits = [];

  DateTime _lastTick;
  GpsFix? _anchor; // last position that counted
  final List<GpsFix> _recent = [];
  final List<_Sample> _window = [];
  int _segment = 0;
  int _rejected = 0;
  int _lastSplitMs = 0;
  bool _speedReported = false;
  DateTime? _stillSince;
  DateTime? _movingSince;
  double? _smoothedAlt;
  double? _referenceAlt;

  void tick(DateTime now) {
    final elapsed = now.difference(_lastTick).inMilliseconds;
    if (elapsed <= 0) return;
    _lastTick = now;
    if (userPaused) return;
    activeMs += elapsed;
    if (!autoPaused) movingMs += elapsed;
  }

  void pause(DateTime now) {
    tick(now);
    userPaused = true;
  }

  void resume(DateTime now) {
    tick(now);
    userPaused = false;
    autoPaused = false;
    _newSegment();
  }

  void addFix(GpsFix fix, DateTime now) {
    tick(now);
    if (userPaused || fix.accuracy > maxAccuracyM) return;
    _updateAutoPause(fix, now);

    final anchor = _anchor;
    if (anchor == null) {
      _anchor = fix;
      _addPoint(fix);
      return;
    }
    if (autoPaused) {
      _anchor = fix;
      return;
    }

    final seconds = fix.time.difference(anchor.time).inMilliseconds / 1000;
    if (seconds <= 0) return;
    final step = haversineMeters(anchor.lat, anchor.lng, fix.lat, fix.lng);
    if (step / seconds > maxSpeedMps) {
      // One bad fix is skipped. Several in a row mean we really are elsewhere,
      // so carry on from here without counting the gap.
      _rejected++;
      if (_rejected >= 5) {
        _newSegment();
        _anchor = fix;
        _addPoint(fix);
      }
      return;
    }
    _rejected = 0;
    // Small wobbles while standing still must not add distance.
    if (step < math.max(3.0, math.min(fix.accuracy * 0.25, 6.0))) return;

    final previousDistance = distanceM;
    final previousMs = points.isEmpty ? movingMs : points.last.tMs;
    distanceM += step;
    _anchor = fix;
    _updateElevation(fix.alt);
    _addPoint(fix);
    _recordSplits(previousDistance, previousMs);

    _window.add(_Sample(movingMs, distanceM));
    while (_window.length > 2 && _window.last.ms - _window[1].ms >= 20000) {
      _window.removeAt(0);
    }
  }

  /// Pace over the last 20 seconds or so.
  double? get currentPaceSecPerKm {
    if (userPaused || autoPaused || _window.length < 2) return null;
    final first = _window.first;
    final last = _window.last;
    if (movingMs - last.ms > 10000) return null;
    final meters = last.distanceM - first.distanceM;
    final ms = last.ms - first.ms;
    if (meters < 15 || ms <= 0) return null;
    return (ms / 1000) / (meters / 1000);
  }

  double? get averagePaceSecPerKm =>
      distanceM < 50 ? null : (movingMs / 1000) / (distanceM / 1000);

  /// Running burns roughly 1 kcal per kg per km.
  int calories(double weightKg) => (weightKg * distanceM / 1000).round();

  /// The full kilometres plus the unfinished one.
  List<Split> splitsWithPartial() {
    final rest = distanceM - splits.length * 1000;
    if (rest < 10) return List.of(splits);
    return [
      ...splits,
      Split(km: splits.length + 1, distanceM: rest, durationMs: movingMs - _lastSplitMs),
    ];
  }

  void _newSegment() {
    _segment++;
    _anchor = null;
    _recent.clear();
    _window.clear();
    _rejected = 0;
    _stillSince = null;
    _movingSince = null;
  }

  void _addPoint(GpsFix fix) {
    points.add(TrackPoint(
      lat: fix.lat,
      lng: fix.lng,
      alt: fix.alt,
      tMs: movingMs,
      distanceM: distanceM,
      segment: _segment,
    ));
  }

  void _recordSplits(double previousDistance, int previousMs) {
    while (distanceM >= (splits.length + 1) * 1000) {
      final target = (splits.length + 1) * 1000.0;
      final span = distanceM - previousDistance;
      final f = span <= 0 ? 1.0 : math.min(1.0, math.max(0.0, (target - previousDistance) / span));
      final crossed = (previousMs + (movingMs - previousMs) * f).round();
      splits.add(Split(km: splits.length + 1, distanceM: 1000, durationMs: crossed - _lastSplitMs));
      _lastSplitMs = crossed;
    }
  }

  /// GPS altitude is noisy, so smooth it and only count climbs of 3 m or more.
  void _updateElevation(double alt) {
    final previous = _smoothedAlt;
    final smoothed = previous == null ? alt : previous * 0.8 + alt * 0.2;
    _smoothedAlt = smoothed;
    final reference = _referenceAlt;
    if (reference == null || smoothed < reference) {
      _referenceAlt = smoothed;
    } else if (smoothed - reference >= 3) {
      elevationGainM += smoothed - reference;
      _referenceAlt = smoothed;
    }
  }

  /// Pauses after 5 seconds standing still and resumes once moving again.
  void _updateAutoPause(GpsFix fix, DateTime now) {
    _recent.add(fix);
    while (_recent.length > 2 && fix.time.difference(_recent[1].time).inSeconds >= 5) {
      _recent.removeAt(0);
    }
    final reported = fix.speed;
    if (reported != null && reported > 0.5) _speedReported = true;
    if (!autoPause) return;

    double? speed;
    if (_speedReported && reported != null) {
      speed = reported;
    } else {
      final first = _recent.first;
      final seconds = fix.time.difference(first.time).inMilliseconds / 1000;
      if (seconds >= 3) {
        speed = haversineMeters(first.lat, first.lng, fix.lat, fix.lng) / seconds;
      }
    }
    if (speed == null) return;

    if (!autoPaused) {
      if (speed >= 0.6) {
        _stillSince = null;
        return;
      }
      final since = _stillSince ?? now;
      _stillSince = since;
      if (now.difference(since).inSeconds >= 5) {
        autoPaused = true;
        _movingSince = null;
        _window.clear();
      }
    } else {
      if (speed <= 1.1) {
        _movingSince = null;
        return;
      }
      final since = _movingSince ?? now;
      _movingSince = since;
      if (now.difference(since).inMilliseconds >= 1500) {
        autoPaused = false;
        _stillSince = null;
      }
    }
  }
}
