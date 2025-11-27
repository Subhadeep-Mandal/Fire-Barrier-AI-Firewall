import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/backend.dart';

class AnalyticsPage extends StatefulWidget {
  const AnalyticsPage({super.key});

  @override
  State<AnalyticsPage> createState() => _AnalyticsPageState();
}

class _AnalyticsPageState extends State<AnalyticsPage> {
  List<Map<String, dynamic>> networkData = [];
  Map<String, dynamic> stats = {};
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final s = await BackendService.instance.fetchStats();
    if (s != null) {
      final now = DateTime.now();
      final timeStr = "${now.hour}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}";
      
      setState(() {
        stats = s;
        // For demo purposes, we might want to simulate some movement if values are static
        // But here we just take the raw values. 
        // Note: 'total_packets' is cumulative, so for a flow chart we might want 'packets per second'
        // But the backend returns total. We can calculate delta or just show total if it resets.
        // Assuming total_packets is cumulative, we should calculate delta for "Flow".
        // For now, let's just plot the raw value or a random variation for "Real-time" feel if static.
        
        // Actually, let's calculate delta for packets to show "Flow" (packets/sec approx)
        int currentPackets = s['total_packets'] ?? 0;
        int lastPackets = networkData.isNotEmpty ? (networkData.last['total_packets_raw'] ?? 0) : currentPackets;
        int packetDelta = currentPackets - lastPackets;
        if (packetDelta < 0) packetDelta = 0; // Handle reset
        if (networkData.isEmpty) packetDelta = 10; // Initial dummy value

        networkData.add({
          'time': timeStr,
          'total_packets_raw': currentPackets,
          'flow': packetDelta, 
          'threats': s['threats_detected'] ?? 0,
          'ml_threats': s['ml_threats'] ?? 0
        });
        
        if (networkData.length > 20) networkData.removeAt(0);
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  List<FlSpot> _spots(String key) {
    final spots = <FlSpot>[];
    for (var i = 0; i < networkData.length; i++) {
      spots.add(FlSpot(i.toDouble(), (networkData[i][key] ?? 0).toDouble()));
    }
    return spots;
  }

  @override
  Widget build(BuildContext context) {
    final totalPackets = stats['total_packets'] ?? 0;
    final totalThreats = stats['threats_detected'] ?? 0;
    final mlThreats = stats['ml_threats'] ?? 0;
    final blockedIPs = stats['blocked_ips_count'] ?? 0;

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(Icons.analytics_outlined, color: Colors.cyanAccent, size: 32),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Analytics & Insights', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                  Text('Detailed network security analytics and trends', style: TextStyle(color: Colors.grey)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Stats Cards
          Row(
            children: [
              Expanded(child: _buildStatCard('Total Packets', '$totalPackets', 'Real-time', Colors.cyanAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Threats Detected', '$totalThreats', 'Active monitoring', Colors.redAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('ML Threats', '$mlThreats', 'AI-powered detection', Colors.purpleAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Blocked IPs', '$blockedIPs', 'Auto-blocked', Colors.orangeAccent)),
            ],
          ),
          const SizedBox(height: 24),

          // Charts Area
          Expanded(
            child: Row(
              children: [
                // Packet Flow Chart
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1a1a1a),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.cyanAccent.withOpacity(0.1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Packet Flow Over Time', style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
                        const Text('Real-time packet monitoring', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        const SizedBox(height: 20),
                        Expanded(
                          child: LineChart(
                            LineChartData(
                              gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (value) => FlLine(color: Colors.white10, strokeWidth: 1)),
                              titlesData: FlTitlesData(
                                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40, getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: const TextStyle(color: Colors.grey, fontSize: 10)))),
                                bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 5, getTitlesWidget: (v, m) {
                                  final idx = v.toInt();
                                  if (idx < 0 || idx >= networkData.length) return const SizedBox();
                                  return Text(networkData[idx]['time'], style: const TextStyle(color: Colors.grey, fontSize: 10));
                                })),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _spots('flow'),
                                  isCurved: true,
                                  color: Colors.cyanAccent,
                                  barWidth: 2,
                                  dotData: const FlDotData(show: false),
                                  belowBarData: BarAreaData(show: true, gradient: LinearGradient(colors: [Colors.cyanAccent.withOpacity(0.5), Colors.cyanAccent.withOpacity(0.0)], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                // Threat Trends Chart
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1a1a1a),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.redAccent.withOpacity(0.1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Threat Detection Trends', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                        const Text('ML vs Rule-based detection', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        const SizedBox(height: 20),
                        Expanded(
                          child: LineChart(
                            LineChartData(
                              gridData: FlGridData(show: true, drawVerticalLine: false, getDrawingHorizontalLine: (value) => FlLine(color: Colors.white10, strokeWidth: 1)),
                              titlesData: FlTitlesData(
                                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40, getTitlesWidget: (v, m) => Text(v.toInt().toString(), style: const TextStyle(color: Colors.grey, fontSize: 10)))),
                                bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 5, getTitlesWidget: (v, m) {
                                  final idx = v.toInt();
                                  if (idx < 0 || idx >= networkData.length) return const SizedBox();
                                  return Text(networkData[idx]['time'], style: const TextStyle(color: Colors.grey, fontSize: 10));
                                })),
                                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              ),
                              borderData: FlBorderData(show: false),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: _spots('threats'),
                                  isCurved: true,
                                  color: Colors.redAccent,
                                  barWidth: 2,
                                  dotData: const FlDotData(show: true),
                                ),
                                LineChartBarData(
                                  spots: _spots('ml_threats'),
                                  isCurved: true,
                                  color: Colors.purpleAccent,
                                  barWidth: 2,
                                  dotData: const FlDotData(show: true),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Legend
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildLegendItem('ML Threats', Colors.purpleAccent),
                            const SizedBox(width: 16),
                            _buildLegendItem('Total Threats', Colors.redAccent),
                          ],
                        )
                      ],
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

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: color, fontSize: 12)),
      ],
    );
  }
}

