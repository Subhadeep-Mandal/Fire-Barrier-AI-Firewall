import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/backend_service.dart';

class SystemMonitorPage extends StatefulWidget {
  const SystemMonitorPage({super.key});

  @override
  State<SystemMonitorPage> createState() => _SystemMonitorPageState();
}

class _SystemMonitorPageState extends State<SystemMonitorPage> {
  double _cpu = 0;
  double _ram = 0;
  List<Map<String, dynamic>> _apps = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final stats = await BackendService.instance.fetchSystemStats();
    if (mounted) {
      setState(() {
        _cpu = stats['cpu'];
        _ram = stats['ram'];
        _apps = List<Map<String, dynamic>>.from(stats['apps']);
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: const Color(0xFF071026),
      body: Column(
        children: [
          // Resource Gauges
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF071026),
              boxShadow: [
                BoxShadow(
                  color: Colors.cyan.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildGauge("CPU Usage", _cpu, Colors.cyan),
                _buildGauge("RAM Usage", _ram, Colors.indigoAccent),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Process List Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.apps, color: Colors.cyan),
                const SizedBox(width: 8),
                Text("Active Processes", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text("${_apps.length} Running", style: TextStyle(color: Colors.grey[400])),
              ],
            ),
          ),
          
          const SizedBox(height: 8),
          
          // Process List
          Expanded(
            child: isTablet
              ? GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 3.5,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _apps.length,
                  itemBuilder: (context, index) => _buildProcessCard(index),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _apps.length,
                  itemBuilder: (context, index) => _buildProcessCard(index),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessCard(int index) {
    final app = _apps[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        leading: Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(8),
          ),
          child: app['icon_bytes'] != null 
              ? Image.memory(app['icon_bytes']) 
              : Icon(_getIcon(app['icon']), color: Colors.cyan),
        ),
        title: Text(app['name'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Text("CPU: ${app['cpu']}%", style: TextStyle(color: Colors.grey[400], fontSize: 12)),
                const SizedBox(width: 8),
                Text("RAM: ${app['ram']} MB", style: TextStyle(color: Colors.grey[400], fontSize: 12)),
              ],
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (app['trust_score'] ?? 100) < 50 ? Colors.red.withValues(alpha: 0.2) : Colors.green.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: (app['trust_score'] ?? 100) < 50 ? Colors.red : Colors.green,
                  width: 0.5
                ),
              ),
              child: Text(
                "Trust: ${app['trust_score'] ?? 100}",
                style: TextStyle(
                  fontSize: 10,
                  color: (app['trust_score'] ?? 100) < 50 ? Colors.redAccent : Colors.greenAccent,
                  fontWeight: FontWeight.bold
                ),
              ),
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(app['network'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
            const SizedBox(height: 4),
            Text(app['status'], style: TextStyle(
              color: app['status'] == 'Blocked' ? Colors.redAccent : Colors.greenAccent,
              fontSize: 12
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildGauge(String label, double value, Color color) {
    return Column(
      children: [
        SizedBox(
          height: 100,
          width: 100,
          child: Stack(
            children: [
              PieChart(
                PieChartData(
                  startDegreeOffset: 270,
                  sectionsSpace: 0,
                  centerSpaceRadius: 35,
                  sections: [
                    PieChartSectionData(
                      color: color,
                      value: value,
                      radius: 10,
                      showTitle: false,
                    ),
                    PieChartSectionData(
                      color: color.withValues(alpha: 0.2),
                      value: 100 - value,
                      radius: 10,
                      showTitle: false,
                    ),
                  ],
                ),
              ),
              Center(
                child: Text(
                  "${value.toInt()}%",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey[400])),
      ],
    );
  }

  IconData _getIcon(String type) {
    switch (type) {
      case 'browser': return Icons.public;
      case 'social': return Icons.people;
      case 'chat': return Icons.chat;
      case 'system': return Icons.settings;
      default: return Icons.android;
    }
  }
}
