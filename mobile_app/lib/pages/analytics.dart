import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/backend_service.dart';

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
    if (mounted) {
      final now = DateTime.now();
      final timeStr = "${now.hour}:${now.minute}:${now.second}";
      
      setState(() {
        stats = s;
        int currentPackets = s['total_packets'] ?? 0;
        int lastPackets = networkData.isNotEmpty ? (networkData.last['total_packets_raw'] ?? 0) : currentPackets;
        int packetDelta = currentPackets - lastPackets;
        if (packetDelta < 0) packetDelta = 0;
        if (networkData.isEmpty) packetDelta = 10;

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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 24),
            
            if (isTablet)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildTrafficChart(height: 400)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildThreatChart(height: 400)),
                ],
              )
            else ...[
              _buildTrafficChart(height: 300),
              const SizedBox(height: 24),
              _buildThreatChart(height: 300),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTrafficChart({required double height}) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Network Traffic Flow", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 16),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: true, drawVerticalLine: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                  bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: List.generate(networkData.length, (index) {
                      return FlSpot(index.toDouble(), (networkData[index]['flow'] ?? 0).toDouble());
                    }),
                    isCurved: true,
                    color: Colors.cyan,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(show: true, color: Colors.cyan.withValues(alpha: 0.2)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThreatChart({required double height}) {
    return Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text("Threat Distribution", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 16),
          Expanded(
            child: stats['threat_distribution'] != null && (stats['threat_distribution'] as Map).isNotEmpty
                ? PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                      sections: (stats['threat_distribution'] as Map<String, int>).entries.map((e) {
                        final color = Colors.primaries[e.key.hashCode % Colors.primaries.length];
                        return PieChartSectionData(
                          color: color,
                          value: e.value.toDouble(),
                          title: '${e.key}\n${e.value}',
                          radius: 60,
                          titleStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                        );
                      }).toList(),
                    ),
                  )
                : Center(child: Text("No threat data available", style: TextStyle(color: Colors.grey[400]))),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Analytics & Insights", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
        Text("Detailed network security analytics", style: TextStyle(color: Colors.grey[400])),
      ],
    );
  }
}
