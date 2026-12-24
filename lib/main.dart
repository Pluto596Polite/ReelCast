import 'package:flutter/material.dart';

import 'services/app_state.dart';
import 'services/auth.dart';
import 'services/notifications.dart';
import 'ui/account_screen.dart';
import 'ui/forecast_screen.dart';
import 'ui/gear_screen.dart';
import 'ui/go_screen.dart';
import 'ui/map_screen.dart';
import 'ui/plan_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthService.instance.init();
  await Notifications.instance.init();
  runApp(const ReelCastApp());
}

class ReelCastApp extends StatelessWidget {
  const ReelCastApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ReelCast',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const Shell(),
      );
}

class Shell extends StatelessWidget {
  const Shell({super.key});

  static const _dest = [
    (Icons.map_outlined, Icons.map, 'Map'),
    (Icons.cloud_outlined, Icons.cloud, 'Forecast'),
    (Icons.event_available_outlined, Icons.event_available, 'Go'),
    (Icons.checklist_outlined, Icons.checklist, 'Prep'),
    (Icons.phishing_outlined, Icons.phishing, 'Gear'),
  ];

  @override
  Widget build(BuildContext context) {
    final st = AppState.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([st, AuthService.instance]),
      builder: (context, _) {
        final u = AuthService.instance.user;
        // Keep the map alive across tabs so it doesn't reload.
        final body = IndexedStack(index: st.tab, children: [
          // Pause animations on tabs that are not showing.
          for (final (i, screen) in const [MapScreen(), ForecastScreen(), GoScreen(), PlanScreen(), GearScreen()].indexed) TickerMode(enabled: st.tab == i, child: screen),
        ]);
        final appBar = AppBar(
          title: const Row(mainAxisSize: MainAxisSize.min, children: [ClipRRect(borderRadius: BorderRadius.all(Radius.circular(9)), child: Image(image: AssetImage('assets/logo.png'), width: 34, height: 34)), SizedBox(width: 10), Text('ReelCast')]),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: IconButton(
                tooltip: u == null ? 'Sign in' : (u.displayName ?? u.email ?? 'Account'),
                onPressed: () => openAccount(context),
                icon: CircleAvatar(
                  radius: 17, backgroundColor: sea2,
                  backgroundImage: u?.photoURL != null ? NetworkImage(u!.photoURL!) : null,
                  child: u?.photoURL == null ? (u == null ? const Icon(Icons.person_outline, color: Colors.white, size: 20) : Text(((u.displayName ?? '').isNotEmpty ? u.displayName! : u.email ?? 'A')[0].toUpperCase(), style: const TextStyle(color: Colors.white))) : null,
                ),
              ),
            ),
          ],
        );
        if (context.wide) {
          return Scaffold(
            appBar: appBar,
            body: Row(children: [
              NavigationRail(
                selectedIndex: st.tab,
                onDestinationSelected: st.goTab,
                labelType: NavigationRailLabelType.all,
                indicatorColor: accent.withValues(alpha: .18),
                destinations: [for (final d in _dest) NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2, color: context.cs.primary), label: Text(d.$3))],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ]),
          );
        }
        return Scaffold(
          appBar: appBar,
          body: body,
          bottomNavigationBar: NavigationBar(
            selectedIndex: st.tab,
            onDestinationSelected: st.goTab,
            destinations: [for (final d in _dest) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2, color: context.cs.primary), label: d.$3)],
          ),
        );
      },
    );
  }
}
