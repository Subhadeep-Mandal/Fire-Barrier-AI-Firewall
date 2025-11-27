import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/backend.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic> stats = {
    'total_packets': 0,
    'threats_detected': 0,
    'ml_threats': 0,
    'blocked_ips_count': 0,
    'status': 'connecting...'
  };

  List<dynamic> threats = [];
  List<dynamic> blockedIPs = [];
  List<dynamic> trustScores = []; // Add this
  List<Map<String, dynamic>> networkData = [];
  bool _showLstmToast = true; // Control toast visibility

  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchAll();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchAll());

    BackendService.instance.connectWebSocket((event) {
      try {
        if (event['type'] == 'threat') {
          setState(() {
            threats.insert(0, event['data']);
            if (threats.length > 50) threats = threats.sublist(0, 50);
            stats['threats_detected'] = (stats['threats_detected'] ?? 0) + 1;
          });
        } else if (event['type'] == 'packet') {
          final id = event['data']?['id'] ?? stats['total_packets'];
          setState(() {
            stats['total_packets'] = id;
            _appendNetworkPoint(id, stats['threats_detected'] ?? 0);
          });
        }
      } catch (e) {
        debugPrint('WS event handling error: $e');
      }
    });
  }

  Future<void> _fetchAll() async {
    final s = await BackendService.instance.fetchStats();
    if (s != null) {
      setState(() => stats = {...stats, ...s});
      _appendNetworkPoint(stats['total_packets'] ?? 0, stats['threats_detected'] ?? 0);
    }

    final t = await BackendService.instance.fetchThreats();
    if (t != null) setState(() => threats = t);

    final b = await BackendService.instance.fetchBlockedIPs();
    if (b != null) setState(() => blockedIPs = b['blocked_ips'] ?? []);

    final ts = await BackendService.instance.fetchTrustScores(); // Add this
    if (ts != null) setState(() => trustScores = ts);
  }

  void _appendNetworkPoint(int packets, int threatsCount) {
    final timeStr = TimeOfDay.now().format(context);
    setState(() {
      networkData.add({'time': timeStr, 'packets': packets, 'threats': threatsCount});
      if (networkData.length > 20) networkData.removeAt(0);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    BackendService.instance.closeWebSocket();
    super.dispose();
  }

  List<FlSpot> _spotsFromKey(String key) {
    final List<FlSpot> spots = [];
    for (var i = 0; i < networkData.length; i++) {
      final val = (networkData[i][key] ?? 0).toDouble();
      spots.add(FlSpot(i.toDouble(), val));
    }
    return spots;
  }

  Map<String, dynamic> _getThreatLevel() {
    final count = threats.length;
    if (count == 0) {
      return {'label': 'LOW', 'color': Colors.greenAccent, 'icon': Icons.check_circle_outline};
    } else if (count < 10) {
      return {'label': 'MODERATE', 'color': Colors.orangeAccent, 'icon': Icons.warning_amber_rounded};
    } else {
      return {'label': 'HIGH', 'color': Colors.redAccent, 'icon': Icons.error_outline};
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalPackets = stats['total_packets'] ?? 0;
    final totalThreats = stats['threats_detected'] ?? 0;
    final lstmThreats = stats['lstm_threats'] ?? stats['ml_threats'] ?? 0;
    final blockedCount = stats['blocked_ips_count'] ?? 0;
    final isLstmActive = stats['lstm_trained'] ?? false;
    final threatLevel = _getThreatLevel();

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(Icons.shield_outlined, color: Colors.cyanAccent, size: 32),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('AI-NGFW Dashboard', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                  Text('Real-time Network Security Monitoring', style: TextStyle(color: Colors.grey)),
                ],
              ),
              const Spacer(),
              _buildStatusBadge('running', Colors.green),
              const SizedBox(width: 12),
              _buildStatusBadge('LSTM Active', Colors.indigoAccent),
            ],
          ),
          const SizedBox(height: 24),

          // Stats Cards
          Row(
            children: [
              Expanded(child: _buildStatCard('Total Packets', '$totalPackets', 'Live monitoring', Colors.cyanAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Threats Detected', '$totalThreats', 'Active threats!', Colors.redAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('LSTM Threats', '$lstmThreats', 'Sequential', Colors.indigoAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Blocked IPs', '$blockedCount', 'Auto-blocked', Colors.orangeAccent)),
            ],
          ),
          const SizedBox(height: 24),

          // Threat Level Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1a1a1a),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: (threatLevel['color'] as Color).withOpacity(0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Current Threat Level', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 8),
                    Text(threatLevel['label'], style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: threatLevel['color'])),
                  ],
                ),
                Icon(threatLevel['icon'], size: 64, color: threatLevel['color']),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Network Activity Chart
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1a1a1a),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.cyanAccent.withOpacity(0.1)),
              ),
              child: Stack(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Network Activity', style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 20),
                      Expanded(
                        child: LineChart(
                          LineChartData(
                            gridData: FlGridData(show: true, drawVerticalLine: true, getDrawingHorizontalLine: (v) => FlLine(color: Colors.white10, strokeWidth: 1), getDrawingVerticalLine: (v) => FlLine(color: Colors.white10, strokeWidth: 1)),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40, getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: const TextStyle(color: Colors.grey, fontSize: 10)))),
                              bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                            ),
                            borderData: FlBorderData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots: _spotsFromKey('packets'),
                                isCurved: true,
                                color: Colors.cyanAccent,
                                barWidth: 3,
                                dotData: const FlDotData(show: false),
                                belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [Colors.cyanAccent.withOpacity(0.5), Colors.cyanAccent.withOpacity(0.0)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                              ),
                              LineChartBarData(
                                spots: _spotsFromKey('threats'),
                                isCurved: true,
                                color: Colors.redAccent,
                                barWidth: 3,
                                dotData: const FlDotData(show: false),
                                belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [Colors.redAccent.withOpacity(0.5), Colors.redAccent.withOpacity(0.0)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  // LSTM Active Toast
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutBack,
                    bottom: (lstmThreats > 0 && _showLstmToast) ? 20 : -100,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.indigoAccent.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 8, offset: const Offset(0, 4))],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt, color: Colors.white),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('LSTM Detection Active', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                              Text('$lstmThreats Sequential Threats', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                            onPressed: () => setState(() => _showLstmToast = false),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildStatCard(String title, String value, String subtitle, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 8),
          Text(value, style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.show_chart, size: 12, color: color.withOpacity(0.7)),
              const SizedBox(width: 4),
              Text(subtitle, style: TextStyle(color: color.withOpacity(0.7), fontSize: 10)),
            ],
          )
        ],
      ),
    );
  }
}
