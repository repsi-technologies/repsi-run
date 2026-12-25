// Text formatting and date helpers. Pure Dart, so they are easy to test.

const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String formatDuration(int ms) {
  final total = ms ~/ 1000;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$s';
  return '$m:$s';
}

/// Seconds per kilometre as m:ss, or --:-- when there is no usable pace.
String formatPace(double? secPerKm) {
  if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0 || secPerKm > 3600) {
    return '--:--';
  }
  final total = secPerKm.round();
  return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
}

String formatKm(double meters, {int decimals = 2}) =>
    (meters / 1000).toStringAsFixed(decimals);

String formatDate(DateTime d) =>
    '${weekdayNames[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]}';

String spokenPace(double secPerKm) {
  final total = secPerKm.round();
  final m = total ~/ 60;
  final s = total % 60;
  final minutes = m == 1 ? '1 minute' : '$m minutes';
  return s == 0 ? minutes : '$minutes $s';
}

String spokenDuration(int seconds) {
  if (seconds < 120) return '$seconds seconds';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return s == 0 ? '$m minutes' : '$m minutes $s seconds';
}

String spokenDistance(double meters) {
  if (meters < 1000) return '${meters.round()} metres';
  final km = meters / 1000;
  final text = km == km.roundToDouble() ? km.round().toString() : km.toStringAsFixed(1);
  return '$text kilometres';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Calendar arithmetic that is not thrown off by daylight saving changes.
DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Reads "25", "25:30" or "1:55:00" into seconds.
///
/// With [longRace] set, "4:15" means 4 hours 15 minutes rather than
/// 4 minutes 15 seconds, which is what a marathon runner types. With
/// [hoursFirst] set, that is also true of "12:30", as in an ultra.
int? parseRaceTime(String input, {bool longRace = false, bool hoursFirst = false}) {
  final parts = input.trim().split(':');
  if (parts.length > 3) return null;
  final numbers = <int>[];
  for (final part in parts) {
    final n = int.tryParse(part.trim());
    if (n == null || n < 0) return null;
    numbers.add(n);
  }
  if (numbers.length == 1) return numbers[0] * 60;
  if (numbers.length == 2) {
    if (hoursFirst || (longRace && numbers[0] < 10)) return numbers[0] * 3600 + numbers[1] * 60;
    return numbers[0] * 60 + numbers[1];
  }
  return numbers[0] * 3600 + numbers[1] * 60 + numbers[2];
}
