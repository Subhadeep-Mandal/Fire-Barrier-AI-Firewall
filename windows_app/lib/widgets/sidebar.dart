import 'package:flutter/material.dart';
import '../services/sidebar_controller.dart';
import '../services/navigation_history.dart';

class Sidebar extends StatefulWidget {
  final String? currentRoute;
  const Sidebar({Key? key, this.currentRoute}) : super(key: key);

  @override
  State<Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<Sidebar> with SingleTickerProviderStateMixin {
  bool isCollapsed = false;
  VoidCallback? _listener;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.of(context).size.width;
    // initial collapse logic similar to frontend breakpoints
    if (width < 640) {
      isCollapsed = true;
    } else if (width >= 640 && width < 1024) {
      isCollapsed = true;
    } else {
      isCollapsed = false;
    }
    // listen to global controller, avoid duplicate listeners
    if (_listener != null) {
      SidebarController.instance.isCollapsed.removeListener(_listener!);
    }
    _listener = () {
      if (!mounted) return;
      setState(() => isCollapsed = SidebarController.instance.isCollapsed.value);
    };
    SidebarController.instance.isCollapsed.addListener(_listener!);
  }

  void _navigate(String route) {
    // Defer navigation to the next frame to avoid re-entrancy during pointer handling
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        Navigator.of(context).maybePop();
      } catch (_) {}
      // Use the page-only navigation so the scaffold stays persistent and only
      // the inner page content animates.
      NavigationHistory.instance.navigateTo(route);
    });
  }

  Widget _navItem(IconData icon, String label, String route) {
    final current = widget.currentRoute ?? ModalRoute.of(context)?.settings.name ?? '';
    final active = current == route || (route == '/' && current == '/dashboard');

    final child = Padding(
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: isCollapsed ? 8 : 12),
      child: Row(
        children: [
          Icon(icon, color: active ? Colors.cyan : Colors.white70),
          if (!isCollapsed) ...[
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: TextStyle(color: active ? Colors.cyan : Colors.white70))),
            if (active) Container(width: 8, height: 8, decoration: BoxDecoration(color: Colors.cyan, borderRadius: BorderRadius.circular(4))),
          ],
        ],
      ),
    );

    // show tooltip only when collapsed
    if (isCollapsed) {
      return Tooltip(message: label, child: InkWell(onTap: () => _navigate(route), child: child));
    }

    return InkWell(onTap: () => _navigate(route), child: child);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final targetWidth = isCollapsed || width < 640 ? 80.0 : 256.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: targetWidth,
      color: const Color(0xFF0f1724), // dark slate background
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.all(isCollapsed ? 8 : 16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [Colors.cyan, Colors.blue])),
                    child: const Icon(Icons.shield, color: Colors.white),
                  ),
                  if (!isCollapsed) ...[
                    const SizedBox(width: 12),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('AI-NGFW', style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold)),
                        Text('Next-Gen Firewall', style: TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    )
                  ] else const Spacer(),
                  if (width >= 640 && width < 1024)
                    IconButton(
                      onPressed: () => setState(() => isCollapsed = !isCollapsed),
                      icon: Icon(isCollapsed ? Icons.menu : Icons.close, color: Colors.white70),
                    )
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _navItem(Icons.dashboard, 'Dashboard', '/dashboard'),
                    _navItem(Icons.warning_amber_rounded, 'Threats', '/threats'),
                    _navItem(Icons.block, 'Blocked IPs', '/blocked'),
                    _navItem(Icons.bar_chart, 'Analytics', '/analytics'),
                    // _navItem(Icons.verified_user, 'Trust Scores', '/trust-scores'),
                    // _navItem(Icons.security, 'Virus Protection', '/virus-protection'),
                    _navItem(Icons.bug_report, 'Intrusion Detection', '/intrusion-detection'),
                    _navItem(Icons.vpn_lock, 'Tor Safety Monitor', '/tor-safety'),
                    _navItem(Icons.developer_board, 'System Internals', '/system-monitor'),
                  ],
                ),
              ),
            ),

            // footer status area
            Padding(
              padding: EdgeInsets.all(isCollapsed ? 8 : 12),
              child: isCollapsed
                  ? Container(width: 8, height: 8, decoration: BoxDecoration(color: Colors.green, borderRadius: BorderRadius.circular(4)))
                  : Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF071026),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              Container(width: 8, height: 8, decoration: BoxDecoration(color: Colors.green, borderRadius: BorderRadius.circular(4))),
                              const SizedBox(width: 12),
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Running', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                                  Text('Live monitoring', style: TextStyle(color: Colors.grey, fontSize: 10)),
                                ],
                              ),
                              const Spacer(),
                              const Icon(Icons.show_chart, color: Colors.grey, size: 16),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.deepPurple.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.deepPurple.withOpacity(0.5)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.psychology, color: Colors.deepPurpleAccent, size: 16),
                              SizedBox(width: 8),
                              Text('AI Detection Active', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
            )
          ],
        ),
      ),
    );
  }
}
