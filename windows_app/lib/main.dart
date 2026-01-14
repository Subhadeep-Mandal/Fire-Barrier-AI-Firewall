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
  bool _isSidebarExpanded = true; // Ubuntu-style collapsible sidebar state
  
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

  void _toggleSidebar() {
    setState(() {
      _isSidebarExpanded = !_isSidebarExpanded;
    });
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
        
        // Wide screens: Ubuntu-style collapsible sidebar
        if (width >= 1024) {
          return Scaffold(
            backgroundColor: const Color(0xFF0a1628),
            body: Row(
              children: [
                // Ubuntu-style collapsible sidebar
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  width: _isSidebarExpanded ? 280 : 72,
                  child: _UbuntuSidebar(
                    currentRoute: routeName,
                    isExpanded: _isSidebarExpanded,
                    onToggle: _toggleSidebar,
                  ),
                ),
                // Main content area
                Expanded(
                  child: Column(
                    children: [
                      // Top bar
                      Container(
                        height: 56,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0f1f3d),
                          border: Border(
                            bottom: BorderSide(
                              color: Colors.white.withOpacity(0.1),
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            // Menu toggle button
                            IconButton(
                              icon: Icon(
                                _isSidebarExpanded ? Icons.menu_open : Icons.menu,
                                color: Colors.white70,
                              ),
                              onPressed: _toggleSidebar,
                              tooltip: _isSidebarExpanded ? 'Collapse Sidebar' : 'Expand Sidebar',
                            ),
                            const SizedBox(width: 16),
                            const Text(
                              'FireBarrier',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            const Spacer(),
                            // System status indicators
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.green.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Colors.green.withOpacity(0.5)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.shield, color: Colors.green, size: 16),
                                  SizedBox(width: 6),
                                  Text(
                                    'Protected',
                                    style: TextStyle(
                                      color: Colors.green,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                          ],
                        ),
                      ),
                      // Page content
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
                ),
              ],
            ),
          );
        }

        // Mobile: Drawer with hamburger menu
        return Scaffold(
          appBar: AppBar(
            title: const Text('FireBarrier'),
            backgroundColor: const Color(0xFF151515),
          ),
          drawer: Drawer(
            child: _UbuntuSidebar(
              currentRoute: routeName,
              isExpanded: true,
              onToggle: () {},
            ),
          ),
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

// Ubuntu-style collapsible sidebar
class _UbuntuSidebar extends StatelessWidget {
  final String currentRoute;
  final bool isExpanded;
  final VoidCallback onToggle;

  const _UbuntuSidebar({
    required this.currentRoute,
    required this.isExpanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0a1628),
        border: Border(
          right: BorderSide(
            color: Colors.white.withOpacity(0.1),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // Header
          Container(
            height: 80,
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF3B82F6), Color(0xFF60A5FA)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF3B82F6).withOpacity(0.25),
                        blurRadius: 8,
                        spreadRadius: 0,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.shield, color: Colors.white, size: 24),
                ),
                if (isExpanded) ...[
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'FireBarrier',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'AI-Powered Security',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          
          const Divider(height: 1, color: Color(0xFF1a2838)),
          
          // Navigation items
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _SidebarItem(
                  icon: Icons.dashboard,
                  label: 'Dashboard',
                  route: '/dashboard',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
                _SidebarItem(
                  icon: Icons.warning_amber,
                  label: 'Threats',
                  route: '/threats',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
                _SidebarItem(
                  icon: Icons.block,
                  label: 'Blocked IPs',
                  route: '/blocked',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
                _SidebarItem(
                  icon: Icons.analytics,
                  label: 'Analytics',
                  route: '/analytics',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
                _SidebarItem(
                  icon: Icons.security,
                  label: 'Intrusion Detection',
                  route: '/intrusion-detection',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
                _SidebarItem(
                  icon: Icons.vpn_lock,
                  label: 'TOR Safety',
                  route: '/tor-safety',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
                _SidebarItem(
                  icon: Icons.computer,
                  label: 'System Monitor',
                  route: '/system-monitor',
                  currentRoute: currentRoute,
                  isExpanded: isExpanded,
                ),
              ],
            ),
          ),
          
          // Bottom status (System Active)
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Divider(height: 1, color: Color(0xFF1a2838)),
                const SizedBox(height: 16),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isExpanded ? 12 : 8,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF10B981).withOpacity(0.25),
                        const Color(0xFF10B981).withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF10B981).withOpacity(0.5),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF10B981).withOpacity(0.3),
                        blurRadius: 16,
                        spreadRadius: 0,
                      ),
                      BoxShadow(
                        color: const Color(0xFF10B981).withOpacity(0.15),
                        blurRadius: 8,
                        spreadRadius: -2,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981).withOpacity(0.6),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                      if (isExpanded) ...[
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'System Active',
                            style: TextStyle(
                              color: Color(0xFF10B981),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatefulWidget {
  final IconData icon;
  final String label;
  final String route;
  final String currentRoute;
  final bool isExpanded;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.route,
    required this.currentRoute,
    required this.isExpanded,
  });

  @override
  State<_SidebarItem> createState() => _SidebarItemState();
}

class _SidebarItemState extends State<_SidebarItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isActive = widget.currentRoute == widget.route;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                NavigationHistory.instance.navigateTo(widget.route);
                // Close drawer if in mobile mode
                if (Scaffold.of(context).hasDrawer) {
                  Navigator.pop(context);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.isExpanded ? 16 : 0,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: isActive
                      ? LinearGradient(
                          colors: [
                            const Color(0xFF3B82F6).withOpacity(0.15),
                            const Color(0xFF3B82F6).withOpacity(0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: _isHovered && !isActive
                      ? Colors.white.withOpacity(0.05)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  border: isActive
                      ? Border.all(
                          color: const Color(0xFF3B82F6).withOpacity(0.4),
                          width: 1.5,
                        )
                      : null,
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color: const Color(0xFF3B82F6).withOpacity(0.15),
                            blurRadius: 8,
                            spreadRadius: 0,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : _isHovered
                          ? [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                ),
                child: Row(
                  mainAxisAlignment: widget.isExpanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: isActive
                          ? BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF3B82F6).withOpacity(0.2),
                                  blurRadius: 6,
                                  spreadRadius: 0,
                                ),
                              ],
                            )
                          : null,
                      child: Icon(
                        widget.icon,
                        color: isActive
                            ? const Color(0xFF60A5FA)
                            : _isHovered
                                ? Colors.white.withOpacity(0.9)
                                : Colors.white70,
                        size: 22,
                      ),
                    ),
                    if (widget.isExpanded) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.label,
                          style: TextStyle(
                            color: isActive
                                ? Colors.white
                                : _isHovered
                                    ? Colors.white.withOpacity(0.9)
                                    : Colors.white70,
                            fontSize: 14,
                            fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      if (isActive)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFF60A5FA),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF3B82F6).withOpacity(0.3),
                                blurRadius: 4,
                                spreadRadius: 0,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
