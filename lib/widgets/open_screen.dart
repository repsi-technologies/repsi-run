import 'package:material_ui/material_ui.dart';

/// Pushes a screen on top of the current one.
Future<void> openScreen(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
