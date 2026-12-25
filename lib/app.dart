import 'package:material_ui/material_ui.dart';

import 'core/theme.dart';
import 'screens/home_shell.dart';

class RepsiApp extends StatelessWidget {
  const RepsiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Repsi Run',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: const HomeShell(),
    );
  }
}
