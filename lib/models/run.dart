/// The kinds of run a runner can log.
enum RunType { free, easy, long, tempo, intervals, race }

extension RunTypeInfo on RunType {
  String get label => switch (this) {
        RunType.free => 'Free run',
        RunType.easy => 'Easy run',
        RunType.long => 'Long run',
        RunType.tempo => 'Tempo run',
        RunType.intervals => 'Intervals',
        RunType.race => 'Race',
      };
}

RunType runTypeFromName(String? name) =>
    RunType.values.firstWhere((t) => t.name == name, orElse: () => RunType.free);

/// One accepted GPS position along a run.
class TrackPoint {
  const TrackPoint({
    required this.lat,
    required this.lng,
    required this.alt,
    required this.tMs,
    required this.distanceM,
    required this.segment,
  });

  final double lat;
  final double lng;
  final double alt;

  /// Moving time when the point was recorded.
  final int tMs;

  /// Distance covered up to this point.
  final double distanceM;

  /// Increases after each pause so the map does not draw across the gap.
  final int segment;

  List<num> toJson() => [lat, lng, alt, tMs, distanceM, segment];

  factory TrackPoint.fromJson(List<dynamic> j) => TrackPoint(
        lat: (j[0] as num).toDouble(),
        lng: (j[1] as num).toDouble(),
        alt: (j[2] as num).toDouble(),
        tMs: (j[3] as num).toInt(),
        distanceM: (j[4] as num).toDouble(),
        segment: (j[5] as num).toInt(),
      );
}

/// Time taken for one kilometre (the last one may be shorter).
class Split {
  const Split({required this.km, required this.distanceM, required this.durationMs});

  final int km;
  final double distanceM;
  final int durationMs;

  double get paceSecPerKm => distanceM <= 0 ? 0 : (durationMs / 1000) / (distanceM / 1000);

  Map<String, dynamic> toJson() => {'km': km, 'distance_m': distanceM, 'duration_ms': durationMs};

  factory Split.fromJson(Map<String, dynamic> j) => Split(
        km: (j['km'] as num).toInt(),
        distanceM: (j['distance_m'] as num).toDouble(),
        durationMs: (j['duration_ms'] as num).toInt(),
      );
}

/// A finished run. The GPS points are stored separately because they are large.
class Run {
  const Run({
    required this.id,
    required this.startedAt,
    required this.movingMs,
    required this.elapsedMs,
    required this.distanceM,
    required this.elevationGainM,
    required this.calories,
    required this.type,
    required this.title,
    required this.updatedAt,
    this.notes = '',
    this.effort,
    this.workoutId,
    this.splits = const [],
    this.bestEffortsMs = const {},
    this.synced = false,
  });

  final String id;
  final DateTime startedAt;
  final int movingMs;
  final int elapsedMs;
  final double distanceM;
  final double elevationGainM;
  final int calories;
  final RunType type;
  final String title;
  final String notes;

  /// How hard it felt, 1 (very easy) to 10 (all out).
  final int? effort;

  /// The training plan workout this run completed, if any.
  final String? workoutId;
  final List<Split> splits;

  /// Fastest times inside this run, keyed by '1k', '5k', '10k', 'half', 'marathon'.
  final Map<String, int> bestEffortsMs;
  final DateTime updatedAt;
  final bool synced;

  double? get avgPaceSecPerKm =>
      distanceM < 10 ? null : (movingMs / 1000) / (distanceM / 1000);

  Run copyWith({
    RunType? type,
    String? title,
    String? notes,
    int? effort,
    DateTime? updatedAt,
    bool? synced,
  }) {
    return Run(
      id: id,
      startedAt: startedAt,
      movingMs: movingMs,
      elapsedMs: elapsedMs,
      distanceM: distanceM,
      elevationGainM: elevationGainM,
      calories: calories,
      type: type ?? this.type,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      effort: effort ?? this.effort,
      workoutId: workoutId,
      splits: splits,
      bestEffortsMs: bestEffortsMs,
      updatedAt: updatedAt ?? this.updatedAt,
      synced: synced ?? this.synced,
    );
  }

  /// Column names match the `runs` table in Supabase.
  Map<String, dynamic> toRow() => {
        'id': id,
        'started_at': startedAt.toUtc().toIso8601String(),
        'moving_ms': movingMs,
        'elapsed_ms': elapsedMs,
        'distance_m': distanceM,
        'elevation_gain_m': elevationGainM,
        'calories': calories,
        'run_type': type.name,
        'title': title,
        'notes': notes,
        'effort': effort,
        'workout_id': workoutId,
        'splits': splits.map((s) => s.toJson()).toList(),
        'best_efforts': bestEffortsMs,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toJson() => {...toRow(), 'synced': synced};

  factory Run.fromJson(Map<String, dynamic> j, {bool? synced}) {
    return Run(
      id: j['id'] as String,
      startedAt: DateTime.parse(j['started_at'] as String).toUtc(),
      movingMs: (j['moving_ms'] as num).toInt(),
      elapsedMs: (j['elapsed_ms'] as num).toInt(),
      distanceM: (j['distance_m'] as num).toDouble(),
      elevationGainM: (j['elevation_gain_m'] as num? ?? 0).toDouble(),
      calories: (j['calories'] as num? ?? 0).toInt(),
      type: runTypeFromName(j['run_type'] as String?),
      title: j['title'] as String? ?? '',
      notes: j['notes'] as String? ?? '',
      effort: (j['effort'] as num?)?.toInt(),
      workoutId: j['workout_id'] as String?,
      splits: (j['splits'] as List<dynamic>? ?? const [])
          .map((s) => Split.fromJson(Map<String, dynamic>.from(s as Map)))
          .toList(),
      bestEffortsMs: (j['best_efforts'] as Map? ?? const {})
          .map((k, v) => MapEntry(k as String, (v as num).toInt())),
      updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
      synced: synced ?? (j['synced'] as bool? ?? false),
    );
  }
}

/// A run that has been recorded but not yet saved to the history.
class RunDraft {
  const RunDraft(this.run, this.points);

  final Run run;
  final List<TrackPoint> points;
}
