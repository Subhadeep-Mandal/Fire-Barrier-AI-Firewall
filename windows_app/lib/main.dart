import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'pages/dashboard.dart';
import 'pages/analytics.dart';
import 'pages/threats.dart';
import 'pages/blocked_ips.dart';
import 'pages/trust_scores.dart';
import 'pages/system_monitor.dart';
import 'pages/virus_protection.dart';
import 'pages/intrusion_detection.dart';
import 'pages/tor_safety_monitor.dart';
import 'widgets/sidebar.dart';
import 'services/navigation_history.dart';
import 'services/system_monitor_service.dart';

void main() {
  runApp(const FireBarrierApp());
}

class FireBarrierApp extends StatelessWidget {
  const FireBarrierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FireBarrier',
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          primary: Colors.indigo,
          secondary: Colors.cyanAccent,
          surface: Color(0xFF0f1724),
        ),
        scaffoldBackgroundColor: const Color(0xFF071026),
        primarySwatch: Colors.indigo,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        textTheme: Theme.of(context).textTheme.apply(bodyColor: Colors.white, displayColor: Colors.white),
        appBarTheme: const AppBarTheme(backgroundColor: Color(0xFF071026), elevation: 1),
      ),
      home: const AppScaffold(),
    );
  }
}

class AppScaffold extends StatefulWidget {
  const AppScaffold({super.key});

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  @override
  void initState() {
    super.initState();
    // Start system monitoring globally
    SystemMonitorService.instance.startMonitoring();

    // ensure initial route is set
    if (NavigationHistory.instance.currentRoute.value.isEmpty) {
      NavigationHistory.instance.currentRoute.value = '/dashboard';
      NavigationHistory.instance.navigateTo('/dashboard');
    }
  }

  Widget _pageForRoute(String route) {
    switch (route) {
      case '/analytics':
        return const AnalyticsPage();
      case '/threats':
        return const ThreatsPage();
      case '/blocked':
        return const BlockedIPsPage();
      case '/trust-scores':
        return const TrustScoresPage();
      case '/virus-protection':
        return const VirusProtectionPage();
      case '/intrusion-detection':
        return const IntrusionDetectionPage();
      case '/tor-safety':
        return const TorSafetyMonitorPage();
      case '/system-monitor':
        return const SystemMonitorPage();
      case '/dashboard':
      default:
        return const DashboardPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    return ValueListenableBuilder<String>(
      valueListenable: NavigationHistory.instance.currentRoute,
      builder: (context, routeName, _) {
        final page = _pageForRoute(routeName);
        // On wide screens show persistent sidebar, otherwise use Drawer
        if (width >= 1024) {
          return Scaffold(
            appBar: AppBar(title: const Text('FireBarrier')),
            body: Row(
              children: [
                // fixed sidebar
                Sidebar(currentRoute: routeName),
                Expanded(
                  child: Shortcuts(
                    shortcuts: {
                      LogicalKeySet(LogicalKeyboardKey.digit1): const _NavIntent('/dashboard'),
                      LogicalKeySet(LogicalKeyboardKey.digit2): const _NavIntent('/threats'),
                      LogicalKeySet(LogicalKeyboardKey.digit3): const _NavIntent('/blocked'),
                      LogicalKeySet(LogicalKeyboardKey.digit4): const _NavIntent('/analytics'),
                      LogicalKeySet(LogicalKeyboardKey.digit5): const _NavIntent('/trust-scores'),
                      LogicalKeySet(LogicalKeyboardKey.digit6): const _NavIntent('/system-monitor'),
                      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit1): const _NavIntent('/dashboard'),
                      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit2): const _NavIntent('/threats'),
                      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit3): const _NavIntent('/blocked'),
                      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit4): const _NavIntent('/analytics'),
                      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit5): const _NavIntent('/trust-scores'),
                      LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit6): const _NavIntent('/system-monitor'),
                    },
                    child: Actions(
                      actions: {
                        _NavIntent: CallbackAction<_NavIntent>(onInvoke: (intent) {
                          if (intent.route != routeName) NavigationHistory.instance.navigateTo(intent.route);
                          return null;
                        }),
                      },
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 250),
                        child: KeyedSubtree(key: ValueKey(routeName), child: page),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('FireBarrier'),
          ),
          drawer: Drawer(child: Sidebar(currentRoute: routeName)),
          body: Shortcuts(
            shortcuts: {
              LogicalKeySet(LogicalKeyboardKey.digit1): const _NavIntent('/dashboard'),
              LogicalKeySet(LogicalKeyboardKey.digit2): const _NavIntent('/threats'),
              LogicalKeySet(LogicalKeyboardKey.digit3): const _NavIntent('/blocked'),
              LogicalKeySet(LogicalKeyboardKey.digit4): const _NavIntent('/analytics'),
              LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit1): const _NavIntent('/dashboard'),
              LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit2): const _NavIntent('/threats'),
              LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit3): const _NavIntent('/blocked'),
              LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit4): const _NavIntent('/analytics'),
            },
            child: Actions(
              actions: {
                _NavIntent: CallbackAction<_NavIntent>(onInvoke: (intent) {
                  if (intent.route != routeName) NavigationHistory.instance.navigateTo(intent.route);
                  return null;
                }),
              },
              child: page,
            ),
          ),
        );
      },
    );
  }
}

class _NavIntent extends Intent {
  final String route;
  const _NavIntent(this.route);
}
