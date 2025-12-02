import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/backend_service.dart';
import '../services/notification_service.dart';
import '../widgets/stat_card.dart';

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
  };
  List<Map<String, dynamic>> networkData = [];
  List<dynamic> trustScores = [];
  Timer? _pollTimer;
  bool _isVpnActive = false;

  @override
  void initState() {
    super.initState();
    BackendService.instance.init(); // Start simulation
    _isVpnActive = BackendService.instance.isVpnActive;
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateStats());
    
    // Listen to VPN state changes
    BackendService.instance.vpnStateStream.listen((isActive) {
      if (mounted) {
        setState(() {
          _isVpnActive = isActive;
        });
      }
    });
  }

  Future<void> _updateStats() async {
    final s = await BackendService.instance.fetchStats();
    final ts = await BackendService.instance.fetchTrustScores();
    if (mounted) {
      setState(() {
        stats = s;
        trustScores = ts;
        _appendNetworkPoint(stats['total_packets'] ?? 0);
      });
    }
  }

  void _appendNetworkPoint(int packets) {
    // Calculate delta for "packets per second" visualization
    int lastPackets = networkData.isNotEmpty ? networkData.last['raw'] : packets;
    int delta = packets - lastPackets;
    if (delta < 0) delta = 0; // Reset handling
    if (networkData.isEmpty) delta = 10;

    setState(() {
      networkData.add({'val': delta, 'raw': packets});
      if (networkData.length > 20) networkData.removeAt(0);
    });
  }

  void _toggleVpn() async {
    if (_isVpnActive) {
      await BackendService.instance.stopVPN();
      NotificationService().showNotification(
        id: 1,
        title: "Protection Disabled",
        body: "FireBarrier is no longer monitoring your traffic.",
      );
    } else {
      await BackendService.instance.startVPN();
      NotificationService().showNotification(
        id: 1,
        title: "Protection Enabled",
        body: "FireBarrier is actively protecting your device.",
      );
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
    final crossAxisCount = isTablet ? 4 : 2;
    final childAspectRatio = isTablet ? 1.2 : 1.5;

    int currentPPS = 0;
    double percentChange = 0.0;
    if (networkData.isNotEmpty) {
      currentPPS = networkData.last['val'];
      if (networkData.length > 1) {
        int prevPPS = networkData[networkData.length - 2]['val'];
        if (prevPPS > 0) {
          percentChange = ((currentPPS - prevPPS) / prevPPS) * 100;
        } else if (currentPPS > 0) {
          percentChange = 100.0;
        }
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent, // Handled by Main Theme
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _toggleVpn,
        backgroundColor: _isVpnActive ? Colors.cyanAccent : Colors.redAccent,
        icon: Icon(_isVpnActive ? Icons.shield : Icons.power_settings_new, color: Colors.black),
        label: Text(
          _isVpnActive ? "PROTECTED" : "UNPROTECTED",
          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF071026), Color(0xFF0f1724)],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "FireBarrier",
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      Text(
                        "Enterprise Security",
                        style: TextStyle(fontSize: 14, color: Colors.cyanAccent),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      _buildStatusBadge("LSTM", Colors.indigoAccent),
                      const SizedBox(width: 8),
                      _buildStatusBadge("CNN", Colors.tealAccent),
                    ],
                  )
                ],
              ),
              const SizedBox(height: 20),
              
              // Stats Grid
              GridView.count(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                childAspectRatio: childAspectRatio,
                children: [
                  StatCard(
                    title: "Total Packets",
                    value: "${stats['total_packets']}",
                    color: Colors.blueAccent,
                    icon: Icons.network_check,
                  ),
                  StatCard(
                    title: "Threats",
                    value: "${stats['threats_detected']}",
                    color: Colors.redAccent,
                    icon: Icons.warning,
                  ),
                  StatCard(
                    title: "Blocked",
                    value: "${stats['blocked_ips_count']}",
                    color: Colors.greenAccent,
                    icon: Icons.block,
                  ),
                  StatCard(
                    title: "AI Detected",
                    value: "${stats['ml_threats']}",
                    color: Colors.purpleAccent,
                    icon: Icons.psychology,
                  ),
                ],
              ),

              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Network Traffic (PPS)",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        "$currentPPS PPS",
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                      ),
                      Text(
                        "${percentChange >= 0 ? '+' : ''}${percentChange.toStringAsFixed(1)}%",
                        style: TextStyle(
                          fontSize: 12,
                          color: percentChange >= 0 ? Colors.greenAccent : Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              // Chart
              Container(
                height: 200,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A2236),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                ),
                child: LineChart(
                  LineChartData(
                    gridData: FlGridData(show: false),
                    titlesData: FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        spots: List.generate(networkData.length, (index) {
                          return FlSpot(index.toDouble(), networkData[index]['val'].toDouble());
                        }),
                        isCurved: true,
                        color: Colors.cyanAccent,
                        barWidth: 3,
                        dotData: FlDotData(show: false),
                        belowBarData: BarAreaData(
                          show: true,
                          color: Colors.cyanAccent.withValues(alpha: 0.2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
              const Text(
                "Zero Trust Scores",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
              const SizedBox(height: 16),
              
              // Zero Trust List
              SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: trustScores.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final item = trustScores[index];
                    final score = (item['score'] ?? 50).toInt();
                    final status = item['status'] ?? 'NEUTRAL';
                    Color color = Colors.orangeAccent;
                    if (score >= 80) color = Colors.greenAccent;
                    if (score < 40) color = Colors.redAccent;

                    return Container(
                      width: 140,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1A2236),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: color.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(item['ip_address'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white70)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text("$score", style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.bold)),
                              const Spacer(),
                              Icon(Icons.shield, color: color, size: 18),
                            ],
                          ),
                          Text(status, style: TextStyle(color: color, fontSize: 10)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 10)),
    );
  }
}
