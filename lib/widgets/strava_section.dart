import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../strava/strava_service.dart';

const stravaOrange = Color(0xFFFC5200);

/// Connecting and disconnecting Strava, shown in Settings.
class StravaSection extends StatelessWidget {
  const StravaSection({super.key});

  @override
  Widget build(BuildContext context) {
    final strava = context.watch<StravaService>();
    final name = strava.name;
    final message = strava.message;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (strava.connected) ...[
            Text(name == null ? 'Connected to Strava.' : 'Connected to Strava as $name.'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Upload new runs by themselves'),
              value: strava.autoUpload,
              onChanged: strava.setAutoUpload,
            ),
            OutlinedButton(
              onPressed: strava.busy ? null : strava.disconnect,
              child: const Text('Disconnect Strava'),
            ),
          ] else ...[
            const Text('Your runs appear on Strava as soon as you save them.'),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: stravaOrange,
                foregroundColor: Colors.white,
              ),
              onPressed: strava.busy ? null : strava.connect,
              child: const Text('Connect with Strava'),
            ),
          ],
          if (message != null) ...[const SizedBox(height: 8), Text(message)],
        ],
      ),
    );
  }
}
