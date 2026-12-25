import 'package:material_ui/material_ui.dart';

import '../training/strength_library.dart';
import '../widgets/open_screen.dart';
import 'strength_screen.dart';

/// Every routine, to do whenever you like.
class ExercisesScreen extends StatelessWidget {
  const ExercisesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Exercises')),
      body: ListView(
        children: [
          for (final entry in routines.entries)
            ListTile(
              leading: const Icon(Icons.fitness_center),
              title: Text(entry.value.title),
              subtitle: Text(entry.value.about),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openScreen(context, StrengthScreen(routineId: entry.key)),
            ),
        ],
      ),
    );
  }
}
