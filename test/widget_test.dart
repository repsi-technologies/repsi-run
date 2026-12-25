import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:repsi_run/training/stats.dart';
import 'package:repsi_run/widgets/weekly_chart.dart';

void main() {
  testWidgets('the weekly chart shows the latest week and reacts to taps', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: WeeklyChart(
          weeks: [
            WeekTotal(DateTime(2027, 1, 4), 12),
            WeekTotal(DateTime(2027, 1, 11), 18.5),
          ],
        ),
      ),
    ));
    expect(find.text('18.5 km'), findsOneWidget);

    final bars = find.descendant(
      of: find.byType(WeeklyChart),
      matching: find.byType(GestureDetector),
    );
    await tester.tap(bars.first);
    await tester.pump();

    expect(find.text('12.0 km'), findsOneWidget);
  });
}
