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

    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: EdgeInsets.symmetric(vertical: 4, horizontal: isCollapsed ? 8 : 12),
      padding: EdgeInsets.symmetric(vertical: 12, horizontal: isCollapsed ? 12 : 16),
      decoration: BoxDecoration(
        color: active 
            ? const Color(0xFF1e3a8a).withOpacity(0.4)  // Deep blue for active
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: active 
            ? Border.all(color: const Color(0xFF3b82f6).withOpacity(0.5), width: 1.5)
            : null,
        boxShadow: active 
            ? [BoxShadow(color: const Color(0xFF3b82f6).withOpacity(0.2), blurRadius: 8, spreadRadius: 1)]
            : null,
      ),
      child: Row(
        children: [
          Icon(
            icon, 
            color: active ? const Color(0xFF60a5fa) : Colors.white60,
            size: 22,
          ),
          if (!isCollapsed) ...[
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label, 
                style: TextStyle(
                  color: active ? Colors.white : Colors.white70,
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  letterSpacing: 0.3,
                ),
              ),
            ),
            if (active) 
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: const Color(0xFF60a5fa),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF60a5fa).withOpacity(0.5),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );

    // show tooltip only when collapsed
    if (isCollapsed) {
      return Tooltip(
        message: label,
        preferBelow: false,
        verticalOffset: 10,
        textStyle: const TextStyle(fontSize: 12, color: Colors.white),
        decoration: BoxDecoration(
          color: const Color(0xFF1e293b),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF3b82f6).withOpacity(0.3)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _navigate(route),
            borderRadius: BorderRadius.circular(12),
            hoverColor: Colors.white.withOpacity(0.05),
            child: child,
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _navigate(route),
        borderRadius: BorderRadius.circular(12),
        hoverColor: Colors.white.withOpacity(0.05),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final targetWidth = isCollapsed || width < 640 ? 80.0 : 280.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: targetWidth,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0f172a),  // Slate 900
            const Color(0xFF1e293b),  // Slate 800
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Header with gradient
            Container(
              padding: EdgeInsets.all(isCollapsed ? 12 : 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF1e3a8a).withOpacity(0.3),
                    Colors.transparent,
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3b82f6), Color(0xFF1d4ed8)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3b82f6).withOpacity(0.4),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(Icons.shield, color: Colors.white, size: 24),
                  ),
                  if (!isCollapsed) ...[
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'AI-NGFW',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 0.5,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Next-Gen Firewall',
                            style: TextStyle(
                              color: Color(0xFF94a3b8),
                              fontSize: 11,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else 
                    const Spacer(),
                  if (width >= 640 && width < 1024)
                    IconButton(
                      onPressed: () => setState(() => isCollapsed = !isCollapsed),
                      icon: Icon(
                        isCollapsed ? Icons.menu_open : Icons.menu,
                        color: Colors.white70,
                        size: 20,
                      ),
                      tooltip: isCollapsed ? 'Expand Menu' : 'Collapse Menu',
                    )
                ],
              ),
            ),

            const SizedBox(height: 8),

            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _navItem(Icons.dashboard_rounded, 'Dashboard', '/dashboard'),
                    _navItem(Icons.warning_amber_rounded, 'Threats', '/threats'),
                    _navItem(Icons.block_rounded, 'Blocked IPs', '/blocked'),
                    _navItem(Icons.analytics_rounded, 'Analytics', '/analytics'),
                    _navItem(Icons.bug_report_rounded, 'Intrusion Detection', '/intrusion-detection'),
                    _navItem(Icons.vpn_lock_rounded, 'Tor Safety Monitor', '/tor-safety'),
                    _navItem(Icons.developer_board_rounded, 'System Internals', '/system-monitor'),
                  ],
                ),
              ),
            ),

            // footer status area with improved styling
            Container(
              padding: EdgeInsets.all(isCollapsed ? 12 : 16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withOpacity(0.1),
                    width: 1,
                  ),
                ),
                gradient: LinearGradient(
                  colors: [
                    Colors.transparent,
                    const Color(0xFF0f172a).withOpacity(0.5),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              child: isCollapsed
                  ? Column(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: const Color(0xFF10b981),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10b981).withOpacity(0.5),
                                blurRadius: 6,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: const Color(0xFF8b5cf6),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF8b5cf6).withOpacity(0.5),
                                blurRadius: 6,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF064e3b).withOpacity(0.3),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF10b981).withOpacity(0.4),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10b981).withOpacity(0.1),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF10b981),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF10b981).withOpacity(0.5),
                                      blurRadius: 6,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'System Active',
                                      style: TextStyle(
                                        color: Color(0xFF10b981),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'Live monitoring',
                                      style: TextStyle(
                                        color: Color(0xFF6b7280),
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.show_chart,
                                color: Color(0xFF10b981),
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF7c3aed).withOpacity(0.2),
                                const Color(0xFF4c1d95).withOpacity(0.2),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFF8b5cf6).withOpacity(0.5),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF8b5cf6).withOpacity(0.1),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.psychology_rounded,
                                color: Color(0xFFa78bfa),
                                size: 18,
                              ),
                              SizedBox(width: 10),
                              Text(
                                'AI Detection Active',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                              ),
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
