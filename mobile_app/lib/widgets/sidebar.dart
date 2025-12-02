import 'package:flutter/material.dart';

class Sidebar extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final bool isVpnActive;

  const Sidebar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.isVpnActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: const Color(0xFF071026),
      child: Column(
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF1A2236), Color(0xFF071026)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isVpnActive ? Colors.greenAccent : Colors.redAccent, 
                        width: 2
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (isVpnActive ? Colors.greenAccent : Colors.redAccent).withValues(alpha: 0.2),
                          blurRadius: 10,
                        )
                      ],
                    ),
                    child: Icon(
                      isVpnActive ? Icons.shield : Icons.shield_outlined, 
                      size: 40, 
                      color: isVpnActive ? Colors.greenAccent : Colors.redAccent
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "FireBarrier",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isVpnActive ? "Protected" : "Unprotected",
                    style: TextStyle(
                      color: isVpnActive ? Colors.greenAccent : Colors.redAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildNavItem(context, 0, "Dashboard", Icons.dashboard_outlined, Icons.dashboard),
                _buildNavItem(context, 1, "Threats", Icons.warning_amber_outlined, Icons.warning),
                _buildNavItem(context, 2, "Firewall", Icons.security_outlined, Icons.security),
                _buildNavItem(context, 3, "Analytics", Icons.analytics_outlined, Icons.analytics),
                _buildNavItem(context, 4, "Trust Scores", Icons.verified_user_outlined, Icons.verified_user),
                _buildNavItem(context, 5, "Virus Scan", Icons.bug_report_outlined, Icons.bug_report),
                _buildNavItem(context, 6, "System Monitor", Icons.memory_outlined, Icons.memory),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              "v1.0.0 Enterprise",
              style: TextStyle(color: Colors.white30, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(BuildContext context, int index, String title, IconData icon, IconData selectedIcon) {
    final isSelected = selectedIndex == index;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: isSelected ? Colors.indigo.withValues(alpha: 0.2) : Colors.transparent,
        border: isSelected ? Border.all(color: Colors.indigoAccent.withValues(alpha: 0.5)) : null,
      ),
      child: ListTile(
        leading: Icon(
          isSelected ? selectedIcon : icon,
          color: isSelected ? Colors.cyanAccent : Colors.white70,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white70,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        onTap: () {
          onItemSelected(index);
          Navigator.pop(context); // Close drawer
        },
      ),
    );
  }
}
