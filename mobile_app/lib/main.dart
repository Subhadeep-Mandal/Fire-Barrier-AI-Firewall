import 'package:flutter/material.dart';
import 'pages/dashboard.dart';
import 'pages/threats.dart';
import 'pages/blocked_ips.dart';
import 'pages/analytics.dart';
import 'pages/trust_scores.dart';
import 'pages/virus_protection.dart';
import 'pages/system_monitor.dart';
import 'services/backend_service.dart';
import 'services/notification_service.dart';
import 'widgets/sidebar.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService().init();
  runApp(const FireBarrierApp());
}

class FireBarrierApp extends StatelessWidget {
  const FireBarrierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FireBarrier Mobile',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF071026),
        colorScheme: const ColorScheme.dark(
          primary: Colors.indigo,
          secondary: Colors.cyanAccent,
          surface: Color(0xFF0f1724),
          onSurface: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF071026),
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
        ),
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  bool _isVpnActive = false;

  final List<Widget> _pages = [
    const DashboardPage(),
    const ThreatsPage(),
    const BlockedIPsPage(),
    const AnalyticsPage(),
    const TrustScoresPage(),
    const VirusProtectionPage(),
    const SystemMonitorPage(),
  ];

  @override
  void initState() {
    super.initState();
    BackendService.instance.init();
    _isVpnActive = BackendService.instance.isVpnActive;
    BackendService.instance.vpnStateStream.listen((isActive) {
      if (mounted) {
        setState(() {
          _isVpnActive = isActive;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _selectedIndex == 0 
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu, color: Colors.white),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
            )
          : AppBar(
              title: Text(_getTitle(_selectedIndex)),
            ),
      drawer: Sidebar(
        selectedIndex: _selectedIndex,
        onItemSelected: (index) => setState(() => _selectedIndex = index),
        isVpnActive: _isVpnActive,
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedIndex,
          children: _pages,
        ),
      ),
    );
  }

  String _getTitle(int index) {
    switch (index) {
      case 0: return ''; // Dashboard has its own header
      case 1: return 'Threats';
      case 2: return 'Firewall Rules';
      case 3: return 'Analytics';
      case 4: return 'Trust Scores';
      case 5: return 'Virus Protection';
      case 6: return 'System Monitor';
      default: return 'FireBarrier';
    }
  }
}
