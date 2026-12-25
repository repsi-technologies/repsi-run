import '../models/run.dart';

String _escape(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// A run as a GPX 1.1 file, which Strava and most running apps can read.
///
/// Times are the start plus moving time, so pauses do not count.
String buildGpx(Run run, List<TrackPoint> points) {
  final out = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<gpx version="1.1" creator="Repsi Run" xmlns="http://www.topografix.com/GPX/1/1">')
    ..writeln('<trk><name>${_escape(run.title)}</name><type>running</type>');
  int? segment;
  for (final point in points) {
    if (point.segment != segment) {
      if (segment != null) out.writeln('</trkseg>');
      out.writeln('<trkseg>');
      segment = point.segment;
    }
    final time = run.startedAt.toUtc().add(Duration(milliseconds: point.tMs));
    out.writeln(
      '<trkpt lat="${point.lat.toStringAsFixed(6)}" lon="${point.lng.toStringAsFixed(6)}">'
      '<ele>${point.alt.toStringAsFixed(1)}</ele>'
      '<time>${time.toIso8601String()}</time></trkpt>',
    );
  }
  if (segment != null) out.writeln('</trkseg>');
  out.writeln('</trk></gpx>');
  return out.toString();
}
