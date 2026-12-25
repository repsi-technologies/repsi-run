/// Preferences and runner details. Synced to the `profiles` table.
class AppSettings {
  const AppSettings({
    this.voiceCoach = true,
    this.kmAnnouncements = true,
    this.paceAlerts = true,
    this.autoPause = true,
    this.keepScreenOn = true,
    this.weightKg = 70,
    this.shoeName = '',
    this.shoeStartKm = 0,
    this.shoeSince,
    this.updatedAt,
  });

  final bool voiceCoach;
  final bool kmAnnouncements;
  final bool paceAlerts;
  final bool autoPause;
  final bool keepScreenOn;
  final double weightKg;

  /// Current running shoes: mileage is [shoeStartKm] plus runs since [shoeSince].
  final String shoeName;
  final double shoeStartKm;
  final DateTime? shoeSince;

  /// Null until the runner changes something, so defaults never overwrite a
  /// saved profile when signing in on a fresh install.
  final DateTime? updatedAt;

  AppSettings copyWith({
    bool? voiceCoach,
    bool? kmAnnouncements,
    bool? paceAlerts,
    bool? autoPause,
    bool? keepScreenOn,
    double? weightKg,
    String? shoeName,
    double? shoeStartKm,
    DateTime? shoeSince,
    DateTime? updatedAt,
  }) {
    return AppSettings(
      voiceCoach: voiceCoach ?? this.voiceCoach,
      kmAnnouncements: kmAnnouncements ?? this.kmAnnouncements,
      paceAlerts: paceAlerts ?? this.paceAlerts,
      autoPause: autoPause ?? this.autoPause,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      weightKg: weightKg ?? this.weightKg,
      shoeName: shoeName ?? this.shoeName,
      shoeStartKm: shoeStartKm ?? this.shoeStartKm,
      shoeSince: shoeSince ?? this.shoeSince,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'voice_coach': voiceCoach,
        'km_announcements': kmAnnouncements,
        'pace_alerts': paceAlerts,
        'auto_pause': autoPause,
        'keep_screen_on': keepScreenOn,
        'weight_kg': weightKg,
        'shoe_name': shoeName,
        'shoe_start_km': shoeStartKm,
        'shoe_since': shoeSince?.toUtc().toIso8601String(),
        'updated_at': updatedAt?.toUtc().toIso8601String(),
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        voiceCoach: j['voice_coach'] as bool? ?? true,
        kmAnnouncements: j['km_announcements'] as bool? ?? true,
        paceAlerts: j['pace_alerts'] as bool? ?? true,
        autoPause: j['auto_pause'] as bool? ?? true,
        keepScreenOn: j['keep_screen_on'] as bool? ?? true,
        weightKg: (j['weight_kg'] as num? ?? 70).toDouble(),
        shoeName: j['shoe_name'] as String? ?? '',
        shoeStartKm: (j['shoe_start_km'] as num? ?? 0).toDouble(),
        shoeSince: DateTime.tryParse(j['shoe_since'] as String? ?? ''),
        updatedAt: DateTime.tryParse(j['updated_at'] as String? ?? ''),
      );
}
