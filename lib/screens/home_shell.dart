import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../tracking/run_controller.dart';
import 'history_screen.dart';
import 'plan_screen.dart';
import 'progress_screen.dart';
import 'today_screen.dart';

/// The four main tabs.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _screens = <Widget>[
    TodayScreen(),
    PlanScreen(),
    HistoryScreen(),
    ProgressScreen(),
  ];

  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final running = context.select<RunController, bool>((c) => c.active);
    return PopScope<Object?>(
      // Back on this screen closes the app, which would end a run in progress.
      canPop: !running,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your run is still recording. Go to your home screen to leave the app.'),
          ),
        );
      },
      child: Scaffold(
        body: IndexedStack(index: _tab, children: _screens),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today), label: 'Today'),
            NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Plan'),
            NavigationDestination(icon: Icon(Icons.directions_run), label: 'Activity'),
            NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Progress'),
          ],
        ),
      ),
    );
  }
}
