import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/app_state.dart';
import '../models/run.dart';
import '../strava/gpx.dart';
import '../strava/strava_service.dart';
import 'strava_section.dart';

/// Sends one run to Strava, or shares it as a file.
class RunSharing extends StatelessWidget {
  const RunSharing({super.key, required this.run});

  final Run run;

  void _say(BuildContext context, String text) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _upload(BuildContext context, StravaService strava) async {
    try {
      await strava.upload(run);
      if (context.mounted) _say(context, 'Uploaded to Strava.');
    } on StravaException catch (e) {
      if (context.mounted) _say(context, e.message);
    }
  }

  Future<void> _share(BuildContext context) async {
    final points = await context.read<AppState>().trackFor(run.id);
    if (points.length < 2) {
      if (context.mounted) _say(context, 'This run has no GPS route to share.');
      return;
    }
    try {
      final folder = await getTemporaryDirectory();
      final day = run.startedAt.toLocal().toIso8601String().substring(0, 10);
      final file = File('${folder.path}/repsi-run-$day.gpx');
      await file.writeAsString(buildGpx(run, points));
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'application/gpx+xml')]),
      );
    } catch (_) {
      if (context.mounted) _say(context, 'The file could not be shared.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final strava = context.watch<StravaService>();
    final activity = strava.activityId(run.id);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        if (activity != null)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: stravaOrange),
            onPressed: () => launchUrl(
              Uri.https('www.strava.com', '/activities/$activity'),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('View on Strava'),
          )
        else if (strava.connected)
          FilledButton(
            onPressed: strava.busy ? null : () => _upload(context, strava),
            child: Text(strava.busy ? 'Uploading' : 'Upload to Strava'),
          ),
        OutlinedButton(
          onPressed: () => _share(context),
          child: const Text('Share GPX file'),
        ),
      ],
    );
  }
}
