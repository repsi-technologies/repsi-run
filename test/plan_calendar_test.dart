import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repsi_run/models/plan.dart';
import 'package:repsi_run/training/plan_generator.dart';
import 'package:repsi_run/training/strength_library.dart';
import 'package:repsi_run/widgets/plan_calendar.dart';

void main() {
  final monday = DateTime(2027, 1, 4);
  final plan = generatePlan(PlanRequest(
    goal: GoalDistance.tenK,
    startDate: monday,
    daysPerWeek: 4,
    longRunWeekday: DateTime.sunday,
    current5kTimeS: 28 * 60,
    currentWeeklyKm: 25,
  ));

  testWidgets('the calendar shows tomorrow and opens its workout', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Workout? opened;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlanCalendar(plan: plan, today: monday, onOpen: (w) => opened = w),
        ),
      ),
    ));
    expect(find.text('Jan 2027'), findsOneWidget);
    expect(find.text('Today, Mon 4 Jan'), findsOneWidget);

    await tester.tap(find.text('5'));
    await tester.pump();
    expect(find.text('Tomorrow, Tue 5 Jan'), findsOneWidget);

    final workout = plan.workoutsOn(DateTime(2027, 1, 5)).first;
    await tester.ensureVisible(find.text(workout.title));
    await tester.tap(find.text(workout.title));
    expect(opened?.id, workout.id);
  });

  testWidgets('the calendar moves between months', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PlanCalendar(plan: plan, today: monday, onOpen: (_) {}),
        ),
      ),
    ));
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(find.text('Dec 2026'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
  });

  test('every routine a plan can use exists', () {
    for (final workout in plan.allWorkouts) {
      if (!workout.isRun) expect(routines, contains(workout.routineId));
      for (final id in [routineBefore(workout.type), routineAfter(workout.type)]) {
        if (id != null) expect(routines, contains(id));
      }
    }
  });
}
