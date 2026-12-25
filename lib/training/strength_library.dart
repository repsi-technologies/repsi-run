class Exercise {
  const Exercise(this.name, this.sets, this.reps, this.restS, this.cue);

  final String name;
  final int sets;
  final String reps;
  final int restS;
  final String cue;
}

class Routine {
  const Routine({required this.title, required this.exercises});

  final String title;
  final List<Exercise> exercises;
}

/// Bodyweight routines for runners. No equipment needed.
const routines = <String, Routine>{
  'legs-a': Routine(
    title: 'Leg strength A',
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
    exercises: [
      Exercise('Split squats', 3, '10 each leg', 60, 'Drop the back knee straight down.'),
      Exercise('Step-ups', 3, '12 each leg', 60, 'Push through the whole foot on the step.'),
      Exercise('Single-leg calf raises', 3, '12 each leg', 45, 'Use a wall for balance only.'),
      Exercise('Clamshells', 2, '20 each side', 30, 'Keep your hips stacked.'),
      Exercise('Squat jumps', 3, '8 reps', 90, 'Land quietly. Skip these if your legs are sore.'),
      Exercise('Front plank', 3, '45 s', 45, 'Tighten your stomach, do not let hips sag.'),
    ],
  ),
  'mobility': Routine(
    title: 'Mobility',
    exercises: [
      Exercise('Hip flexor stretch', 2, '45 s each side', 10, 'Tuck your pelvis under.'),
      Exercise('Hamstring stretch', 2, '45 s each side', 10, 'Hinge from the hips.'),
      Exercise('Calf stretch', 2, '45 s each side', 10, 'Once with the knee straight, once bent.'),
      Exercise('Figure-four glute stretch', 2, '45 s each side', 10, 'Relax your shoulders.'),
      Exercise('Ankle circles', 2, '10 each way', 10, 'Slow, full circles.'),
    ],
  ),
};
