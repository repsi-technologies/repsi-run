import 'package:material_ui/material_ui.dart';

import '../training/strength_library.dart';
import '../widgets/brand.dart';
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
        padding: const EdgeInsets.all(16),
        children: [
          for (final entry in routines.entries)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: () => openScreen(context, StrengthScreen(routineId: entry.key)),
                child: Row(
                  children: [
                    ExerciseGif(name: entry.value.exercises.first.name, width: 136),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entry.value.title, style: Theme.of(context).textTheme.titleMedium),
                            Text(entry.value.about, style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
