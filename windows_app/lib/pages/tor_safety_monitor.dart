import 'package:flutter/material.dart';

class TorSafetyMonitorPage extends StatelessWidget {
  const TorSafetyMonitorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF071026),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white24),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.local_fire_department, color: Colors.orange),
                      SizedBox(width: 12),
                      Text(
                        'TOR SAFETY MONITOR',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: const [
                      Text('[View Details]', style: TextStyle(fontFamily: 'monospace')),
                      SizedBox(width: 8),
                      Text('|', style: TextStyle(color: Colors.white24)),
                      SizedBox(width: 8),
                      Text('|', style: TextStyle(color: Colors.white24)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            
            // Grid
            Expanded(
              child: GridView.count(
                crossAxisCount: 3,
                crossAxisSpacing: 24,
                mainAxisSpacing: 24,
                childAspectRatio: 1.5,
                children: [
                  _buildMetricCard(
                    icon: Icons.search,
                    label: 'DETECTED',
                    value: '142',
                    subtext: 'connections',
                    color: Colors.cyanAccent,
                  ),
                  _buildMetricCard(
                    icon: Icons.shield,
                    label: 'BLOCKED',
                    value: '89',
                    subtext: 'connections',
                    color: Colors.white,
                  ),
                  _buildMetricCard(
                    icon: Icons.language,
                    label: '.ONION',
                    value: '23',
                    subtext: 'queries',
                    color: Colors.white,
                  ),
                  _buildMetricCard(
                    icon: Icons.people,
                    label: 'USERS',
                    value: '8',
                    subtext: 'using TOR',
                    color: Colors.purpleAccent,
                  ),
                  _buildMetricCard(
                    icon: Icons.router,
                    label: 'EXIT NODES',
                    value: '2,341',
                    subtext: 'tracked',
                    color: Colors.white,
                  ),
                  _buildMetricCard(
                    icon: Icons.lock,
                    label: 'OBFUSCATED',
                    value: '20',
                    subtext: 'detected',
                    color: Colors.orangeAccent,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required String label,
    required String value,
    required String subtext,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: color.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  fontFamily: 'monospace',
                  color: color.withOpacity(0.8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            value,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              color: color,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtext,
            style: TextStyle(
              fontSize: 14,
              color: color.withOpacity(0.6),
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}
