import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/app_state.dart';
import '../widgets/brand.dart';
import '../widgets/strava_section.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _account({required bool create}) async {
    final email = _email.text.trim();
    final password = _password.text;
    if (!email.contains('@') || password.length < 8) {
      setState(() => _message = 'Enter your email and a password of at least 8 characters.');
      return;
    }
    final app = context.read<AppState>();
    setState(() {
      _busy = true;
      _message = null;
    });
    String? message;
    try {
      if (create) {
        final ready = await app.signUp(email, password);
        if (!ready) {
          message = 'Open the email we sent and tap the confirmation link. The page may not '
              'load, which is fine. Then come back and sign in.';
        }
      } else {
        await app.signIn(email, password);
      }
    } on AuthException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Could not reach the server. Check your connection and try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
    });
  }

  Future<String?> _ask(String title, String initial, TextInputType keyboard) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, keyboardType: keyboard, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  double? _number(String? text) =>
      text == null ? null : double.tryParse(text.trim().replaceAll(',', '.'));

  Future<void> _editWeight() async {
    final app = context.read<AppState>();
    final text = await _ask(
      'Your weight in kg',
      app.settings.weightKg.toStringAsFixed(0),
      TextInputType.number,
    );
    final weight = _number(text);
    if (weight == null || weight < 30 || weight > 250) return;
    await app.updateSettings(app.settings.copyWith(weightKg: weight));
  }

  Future<void> _newShoes() async {
    final app = context.read<AppState>();
    final name = await _ask('Name of your new shoes', '', TextInputType.text);
    if (name == null || !mounted) return;
    final km = await _ask('Kilometres already on them', '0', TextInputType.number);
    if (km == null) return;
    await app.updateSettings(app.settings.copyWith(
      shoeName: name.trim(),
      shoeStartKm: _number(km) ?? 0,
      shoeSince: DateTime.now().toUtc(),
    ));
  }

  Future<void> _allowBackground() async {
    final status = await Permission.ignoreBatteryOptimizations.request();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        status.isGranted
            ? 'Done. Your phone will not stop tracking to save battery.'
            : 'Not changed. If runs stop with the screen off, change it in the battery settings.',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final settings = app.settings;
    final theme = Theme.of(context);

    Widget section(String title, List<Widget> children) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(title, style: theme.textTheme.titleLarge),
            ),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ],
        );
    Widget toggle(String title, bool value, ValueChanged<bool> onChanged) =>
        SwitchListTile(title: Text(title), value: value, onChanged: onChanged);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          section('Backup', [
            if (app.signedIn) ...[
              ListTile(
                title: Text('Signed in as ${app.email}'),
                subtitle: Text(app.syncing ? 'Backing up' : app.syncMessage ?? 'Signed in.'),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: app.syncing ? null : app.syncNow,
                      child: const Text('Back up now'),
                    ),
                    OutlinedButton(onPressed: app.signOut, child: const Text('Sign out')),
                  ],
                ),
              ),
            ] else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Use the same email as your Supabase account. The free email service '
                      'only writes to that address.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                    ),
                    if (_message != null) ...[
                      const SizedBox(height: 8),
                      Text(_message!, style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy ? null : () => _account(create: false),
                      child: const Text('Sign in'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : () => _account(create: true),
                      child: const Text('Create account'),
                    ),
                  ],
                ),
              ),
          ]),
          section('Strava', [
            const StravaSection(),
          ]),
          section('During a run', [
            toggle(
              'Voice coach',
              settings.voiceCoach,
              (v) => app.updateSettings(settings.copyWith(voiceCoach: v)),
            ),
            toggle(
              'Call out every kilometre',
              settings.kmAnnouncements,
              (v) => app.updateSettings(settings.copyWith(kmAnnouncements: v)),
            ),
            toggle(
              'Tell me when I am off target pace',
              settings.paceAlerts,
              (v) => app.updateSettings(settings.copyWith(paceAlerts: v)),
            ),
            toggle(
              'Pause automatically when I stop',
              settings.autoPause,
              (v) => app.updateSettings(settings.copyWith(autoPause: v)),
            ),
            toggle(
              'Keep the screen on',
              settings.keepScreenOn,
              (v) => app.updateSettings(settings.copyWith(keepScreenOn: v)),
            ),
          ]),
          section('You', [
            ListTile(
              title: const Text('Weight'),
              subtitle: Text('${settings.weightKg.toStringAsFixed(0)} kg, used for calories'),
              onTap: _editWeight,
            ),
            ListTile(
              title: const Text('New shoes'),
              subtitle: Text(
                settings.shoeSince == null
                    ? 'Track how far your shoes have run.'
                    : 'Now wearing ${settings.shoeName.isEmpty ? 'your current pair' : settings.shoeName}.',
              ),
              onTap: _newShoes,
            ),
          ]),
          section('Phone', [
            ListTile(
              title: const Text('Keep tracking with the screen off'),
              subtitle: const Text('Stops your phone from closing the app to save battery.'),
              onTap: _allowBackground,
            ),
          ]),
          const SizedBox(height: 24),
          const Center(child: RepsiLogo()),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
