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
    'lstm_threats': 0,
    'blocked_ips_count': 0,
    'status': 'connecting...'
  };

  List<dynamic> threats = [];
  List<dynamic> blockedIPs = [];
  List<dynamic> trustScores = [];
  List<Map<String, dynamic>> networkData = [];

  bool _showLstmToast = true;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchAll();

    _pollTimer = Timer.periodic(const Duration(seconds: 2), (timer) => _fetchAll());

    // WebSocket listener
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
          });

          _appendNetworkPoint(id, stats['threats_detected'] ?? 0);
        }
      } catch (e) {
        debugPrint('WS error: $e');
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

    final ts = await BackendService.instance.fetchTrustScores();
    if (ts != null) setState(() => trustScores = ts);
  }

  /// Prevents setState during build
  void _appendNetworkPoint(int packets, int threatsCount) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      setState(() {
        networkData.add({
          'time': TimeOfDay.now().format(context),
          'packets': packets,
          'threats': threatsCount
        });

        if (networkData.length > 20) {
          networkData.removeAt(0);
        }
      });
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    BackendService.instance.closeWebSocket();  
    super.dispose();
  }

  Map<String, dynamic> _getThreatLevel() {
    final count = stats['threats_detected'] ?? 0;

    if (count < 250) {
      return {'label': 'LOW', 'color': Colors.greenAccent, 'icon': Icons.check_circle_outline};
    } else if (count < 500) {
      return {'label': 'MODERATE', 'color': Colors.orangeAccent, 'icon': Icons.warning_amber_rounded};
    } else {
      return {'label': 'HIGH', 'color': Colors.redAccent, 'icon': Icons.error_outline};
    }
  }

  List<FlSpot> _spotsFromKey(String key) {
    final List<FlSpot> spots = [];

    for (var i = 0; i < networkData.length; i++) {
      final val = (networkData[i][key] ?? 0).toDouble();
      spots.add(FlSpot(i.toDouble(), val));
    }

    return spots;
  }

  /// Auto-scale Y axis
  double _calculateMaxYAxis() {
    if (networkData.isEmpty) return 10;

    final maxPackets =
    networkData.map((e) => e['packets']).reduce((a, b) => a > b ? a : b);
    final maxThreats =
    networkData.map((e) => e['threats']).reduce((a, b) => a > b ? a : b);

    final high = (maxPackets > maxThreats ? maxPackets : maxThreats).toDouble();

    return high == 0 ? 10 : high * 1.2;
  }

  @override
  Widget build(BuildContext context) {
    final totalPackets = stats['total_packets'] ?? 0;
    final totalThreats = stats['threats_detected'] ?? 0;
    final lstmThreats = stats['lstm_threats'] ?? 0;
    final blockedCount = stats['blocked_ips_count'] ?? 0;

    final isLstmTrained = stats['lstm_trained'] ?? false;
    final lstmCollected = stats['lstm_sequences_collected'] ?? 0;
    final lstmNeeded = stats['lstm_sequences_needed'] ?? 20;

    final denom = lstmNeeded > 0 ? lstmNeeded : 1;
    final lstmProgress = (lstmCollected / denom).clamp(0.0, 1.0);

    final threatLevel = _getThreatLevel();

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            //------------------------------------------
            // HEADER
            //------------------------------------------
            Row(
              children: [
                const Icon(Icons.shield_outlined, color: Colors.cyanAccent, size: 32),
                const SizedBox(width: 16),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('AI-NGFW Dashboard',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                    Text('Real-time Network Security Monitoring',
                        style: TextStyle(color: Colors.grey)),
                  ],
                ),
                const Spacer(),
                _buildStatusBadge('System Active', Colors.green),
                const SizedBox(width: 12),
                _buildStatusBadge(isLstmTrained ? 'LSTM Active' : 'LSTM Training',
                    isLstmTrained ? Colors.indigoAccent : Colors.orange),
                const SizedBox(width: 12),
                _buildStatusBadge((stats['cnn_trained'] ?? false) ? 'CNN Active' : 'CNN Training',
                    (stats['cnn_trained'] ?? false) ? Colors.tealAccent : Colors.orange),
              ],
            ),
            const SizedBox(height: 24),

            //------------------------------------------
            // STAT CARDS
            //------------------------------------------
            Row(
              children: [
                Expanded(
                    child: _buildStatCard('Total Packets', '$totalPackets',
                        'Live monitoring', Colors.cyanAccent, Icons.network_check)),
                const SizedBox(width: 16),
                Expanded(
                  child: isLstmTrained
                      ? _buildStatCard('LSTM Threats', '$lstmThreats',
                      'Sequential Analysis', Colors.purple, Icons.psychology)
                      : _buildTrainingCard(lstmCollected, lstmNeeded, lstmProgress),
                ),
                const SizedBox(width: 16),
                Expanded(
                    child: _buildStatCard('Threats Detected', '$totalThreats',
                        'Active threats!', Colors.redAccent, Icons.warning)),
                const SizedBox(width: 16),
                Expanded(
                    child: _buildStatCard('Blocked IPs', '$blockedCount',
                        'Auto-blocked', Colors.orangeAccent, Icons.block)),
              ],
            ),
            const SizedBox(height: 24),

            //------------------------------------------
            // THREAT LEVEL
            //------------------------------------------
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    (threatLevel['color'] as Color).withOpacity(0.2),
                    Colors.transparent
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: (threatLevel['color'] as Color).withOpacity(0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Current Threat Level',
                          style: TextStyle(color: Colors.grey)),
                      const SizedBox(height: 8),
                      Text(threatLevel['label'],
                          style: TextStyle(
                              fontSize: 48,
                              fontWeight: FontWeight.bold,
                              color: threatLevel['color'])),
                    ],
                  ),
                  Icon(threatLevel['icon'],
                      size: 64, color: threatLevel['color']),
                ],
              ),
            ),
            const SizedBox(height: 24),

            //------------------------------------------
            // NETWORK ACTIVITY GRAPH + TOAST
            //------------------------------------------
            SizedBox(
              height: 320,
              child: Stack(
                children: [
                  _buildNetworkChart(),
                  _buildLstmToastWidget(),
                ],
              ),
            ),
            const SizedBox(height: 24),

            //------------------------------------------
            // ZERO TRUST SCORES
            //------------------------------------------
            if (trustScores.isNotEmpty) ...[
              const Text('Zero Trust Scores',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemCount: trustScores.length > 20 ? 20 : trustScores.length,
                  itemBuilder: (context, index) {
                    final item = trustScores[index];
                    final score = (item['score'] ?? 50).toDouble();
                    final ip = item['ip_address'] ?? 'Unknown';
                    final status = item['status'] ?? 'NEUTRAL';

                    Color color = Colors.grey;
                    if (score >= 80) color = Colors.green;
                    else if (score >= 40) color = Colors.orange;
                    else color = Colors.red;

                    return Container(
                      width: 160,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1a1a1a),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: color.withOpacity(0.3)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ip,
                              style: const TextStyle(
                                  color: Colors.white, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(score.toStringAsFixed(0),
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold)),
                              const Spacer(),
                              Icon(
                                status == 'TRUSTED'
                                    ? Icons.verified_user
                                    : status == 'UNTRUSTED'
                                    ? Icons.gpp_bad
                                    : Icons.shield,
                                color: color,
                              ),
                            ],
                          ),
                          Text(status,
                              style: TextStyle(
                                  color: color.withOpacity(0.7), fontSize: 10)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------
  // UI Helper Widgets
  // -------------------------------------------------------------------

  Widget _buildNetworkChart() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.cyanAccent.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          //------------------------------------------
          // Chart header with legend
          //------------------------------------------
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Network Activity',
                  style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
              Row(
                children: [
                  _buildLegendItem('Packets', Colors.cyanAccent),
                  const SizedBox(width: 16),
                  _buildLegendItem('Threats', Colors.redAccent),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),

          Expanded(
            child: LineChart(
              LineChartData(
                minY: 0,
                maxY: _calculateMaxYAxis(),
                gridData: FlGridData(show: true),
                titlesData: FlTitlesData(
                  bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) => Text(
                        v.toInt().toString(),
                        style: const TextStyle(color: Colors.grey, fontSize: 10),
                      ),
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: _spotsFromKey('packets'),
                    isCurved: true,
                    color: Colors.cyanAccent,
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                  ),
                  LineChartBarData(
                    spots: _spotsFromKey('threats'),
                    isCurved: true,
                    color: Colors.redAccent,
                    barWidth: 3,
                    dotData: const FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLstmToastWidget() {
    final lstmThreats = stats['lstm_threats'] ?? 0;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutBack,
      bottom: (lstmThreats > 0 && _showLstmToast) ? 20 : -120,
      right: 20,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.indigoAccent.withOpacity(0.9),
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 8)
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.bolt, color: Colors.white),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('LSTM Detection Active',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                Text('$lstmThreats Sequential Threats',
                    style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
            const SizedBox(width: 10),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white70, size: 18),
              onPressed: () => setState(() => _showLstmToast = false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  Widget _buildStatusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, String subtitle, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: color.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12)),
              Icon(icon, size: 16, color: color.withOpacity(0.7)),
            ],
          ),
          const SizedBox(height: 12),
          Text(value, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: color.withOpacity(0.7), fontSize: 10)),
        ],
      ),
    );
  }

  Widget _buildTrainingCard(int collected, int needed, double progress) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('LSTM Training', style: TextStyle(color: Colors.grey, fontSize: 12)),
              Icon(Icons.model_training, size: 16, color: Colors.orange),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey[800],
            valueColor: const AlwaysStoppedAnimation(Colors.orange),
          ),
          const SizedBox(height: 8),
          Text('${(progress * 100).toInt()}% Complete',
              style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
          Text('$collected / ${collected + needed} samples',
              style: TextStyle(color: Colors.orange.withOpacity(0.7), fontSize: 10)),
        ],
      ),
    );
  }
}