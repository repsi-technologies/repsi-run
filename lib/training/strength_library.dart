import '../models/plan.dart';

class Exercise {
  const Exercise(this.name, this.sets, this.reps, this.restS, this.cue);

  final String name;
  final int sets;
  final String reps;
  final int restS;
  final String cue;
}

class Routine {
  const Routine({required this.title, required this.about, required this.exercises});

  final String title;

  /// When to do it and how long it takes.
  final String about;
  final List<Exercise> exercises;
}

/// Bodyweight routines for runners. No equipment needed.
const routines = <String, Routine>{
  'warmup': Routine(
    title: 'Warm-up drills',
    about: 'About 5 minutes, before a fast session or a race.',
    exercises: [
      Exercise('Leg swings', 1, '12 each leg', 0, 'Front to back, then side to side.'),
      Exercise('Walking lunges', 1, '8 each leg', 0, 'Long steps, chest up.'),
      Exercise('High knees', 2, '20 s', 15, 'Quick, light steps on your toes.'),
      Exercise('Butt kicks', 2, '20 s', 15, 'Heels up behind you, knees down.'),
      Exercise('Strides', 3, '15 s', 40, 'Speed up smoothly, then slow down. Never sprint flat out.'),
    ],
  ),
  'cooldown': Routine(
    title: 'After-run stretch',
    about: 'About 5 minutes, while your muscles are warm.',
    exercises: [
      Exercise('Calf stretch', 1, '30 s each side', 0, 'Back heel on the ground.'),
      Exercise('Standing quad stretch', 1, '30 s each side', 0, 'Knees together, hold a wall.'),
      Exercise('Hamstring stretch', 1, '30 s each side', 0, 'Hinge from the hips.'),
      Exercise('Hip flexor stretch', 1, '30 s each side', 0, 'Tuck your pelvis under.'),
      Exercise('Figure-four glute stretch', 1, '30 s each side', 0, 'Relax your shoulders.'),
    ],
  ),
  'legs-a': Routine(
    title: 'Leg strength A',
    about: 'About 25 minutes. Squats, lunges and calves.',
    exercises: [
      Exercise('Squats', 3, '12 reps', 60, 'Sit back, keep your heels down.'),
      Exercise('Reverse lunges', 3, '10 each leg', 60, 'Step back softly, front knee over foot.'),
      Exercise('Glute bridges', 3, '15 reps', 45, 'Squeeze at the top for a second.'),
      Exercise('Standing calf raises', 3, '20 reps', 45, 'Lower slowly, all the way down.'),
      Exercise('Single-leg deadlift', 3, '8 each leg', 60, 'Flat back, hips level.'),
      Exercise('Side plank', 3, '30 s each side', 30, 'One straight line from head to feet.'),
    ],
  ),
  'legs-b': Routine(
    title: 'Leg strength B',
    about: 'About 25 minutes. Single-leg work and jumps.',
    exercises: [
      Exercise('Split squats', 3, '10 each leg', 60, 'Drop the back knee straight down.'),
      Exercise('Step-ups', 3, '12 each leg', 60, 'Push through the whole foot on the step.'),
      Exercise('Single-leg calf raises', 3, '12 each leg', 45, 'Use a wall for balance only.'),
      Exercise('Clamshells', 2, '20 each side', 30, 'Keep your hips stacked.'),
      Exercise('Squat jumps', 3, '8 reps', 90, 'Land quietly. Skip these if your legs are sore.'),
      Exercise('Front plank', 3, '45 s', 45, 'Tighten your stomach, do not let hips sag.'),
    ],
  ),
  'core': Routine(
    title: 'Core strength',
    about: 'About 25 minutes. Stomach, back and hips.',
    exercises: [
      Exercise('Dead bug', 3, '10 each side', 45, 'Press your lower back into the floor.'),
      Exercise('Bird dog', 3, '10 each side', 45, 'Reach long, keep your hips still.'),
      Exercise('Front plank', 3, '45 s', 45, 'Tighten your stomach, do not let hips sag.'),
      Exercise('Single-leg glute bridge', 3, '10 each leg', 45, 'Push through your heel, hips level.'),
      Exercise('Side plank leg lifts', 2, '10 each side', 45, 'Drop the lower knee if it is too hard.'),
      Exercise('Back extensions', 3, '12 reps', 45, 'Lift your chest a little, look at the floor.'),
    ],
  ),
  'mobility': Routine(
    title: 'Mobility',
    about: 'About 15 minutes, on an easy day or before bed.',
    exercises: [
      Exercise('Hip flexor stretch', 2, '45 s each side', 10, 'Tuck your pelvis under.'),
      Exercise('Hamstring stretch', 2, '45 s each side', 10, 'Hinge from the hips.'),
      Exercise('Calf stretch', 2, '45 s each side', 10, 'Once with the knee straight, once bent.'),
      Exercise('Figure-four glute stretch', 2, '45 s each side', 10, 'Relax your shoulders.'),
      Exercise('Ankle circles', 2, '10 each way', 10, 'Slow, full circles.'),
    ],
  ),
};

/// Drills to do before this kind of run, if any.
String? routineBefore(WorkoutType type) => switch (type) {
      WorkoutType.tempo || WorkoutType.intervals || WorkoutType.race => 'warmup',
      _ => null,
    };

/// What to do after this kind of run, if anything.
String? routineAfter(WorkoutType type) => type == WorkoutType.strength ? null : 'cooldown';
