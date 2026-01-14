import 'dart:async';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/backend.dart';
import '../utils/toast.dart';

class TorSafetyMonitorPage extends StatefulWidget {
  const TorSafetyMonitorPage({super.key});

  @override
  State<TorSafetyMonitorPage> createState() => _TorSafetyMonitorPageState();
}

class _TorSafetyMonitorPageState extends State<TorSafetyMonitorPage> {
  Map<String, dynamic> torStats = {};
  List<Map<String, dynamic>> connections = [];
  List<Map<String, dynamic>> bridges = [];
  Timer? _pollTimer;
  bool _isLoading = true;
  
  // Historical data for chart
  List<Map<String, dynamic>> detectionHistory = [];
  String _selectedFilter = 'all'; // all, exit_node, bridge, relay

  @override
  void initState() {
    super.initState();
    _fetchData();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchData());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchData() async {
    final stats = await BackendService.instance.fetchTorStats();
    final conns = await BackendService.instance.fetchTorConnections();
    final bridgeData = await BackendService.instance.fetchTorBridges();
    
    if (stats != null && mounted) {
      setState(() {
        torStats = stats;
        connections = conns != null ? List<Map<String, dynamic>>.from(conns['connections'] ?? []) : [];
        bridges = bridgeData != null ? List<Map<String, dynamic>>.from(bridgeData['bridges'] ?? []) : [];
        _isLoading = false;
        
        // Add to history
        final now = DateTime.now();
        detectionHistory.add({
          'time': "${now.hour}:${now.minute.toString().padLeft(2, '0')}",
          'total': stats['total_detections'] ?? 0,
          'exit_nodes': stats['exit_node_detections'] ?? 0,
          'bridges': stats['bridge_detections'] ?? 0,
          'relays': stats['relay_detections'] ?? 0,
        });
        
        if (detectionHistory.length > 15) {
          detectionHistory.removeAt(0);
        }
      });
    } else if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _blockIp(String ip) async {
    final success = await BackendService.instance.blockTorIp(ip);
    if (success && mounted) {
      showToast(context, 'Successfully blocked TOR IP: $ip', success: true);
      _fetchData(); // Refresh data
    } else if (mounted) {
      showToast(context, 'Failed to block IP: $ip', success: false);
    }
  }

  Color _getThreatColor(String level) {
    switch (level.toUpperCase()) {
      case 'CRITICAL':
        return const Color(0xFFDC2626);
      case 'HIGH':
        return const Color(0xFFF59E0B);
      case 'MEDIUM':
        return const Color(0xFFFCD34D);
      default:
        return const Color(0xFF10B981);
    }
  }

  String _calculateThreatLevel(int activeConnections) {
    // Dynamic threat level based on active TOR connections
    if (activeConnections == 0) {
      return 'LOW';
    } else if (activeConnections < 3) {
      return 'MEDIUM';
    } else if (activeConnections < 10) {
      return 'HIGH';
    } else {
      return 'CRITICAL';
    }
  }

  Color _getNetworkTypeColor(String type) {
    switch (type) {
      case 'exit_node':
        return const Color(0xFFEF4444);
      case 'bridge':
        return const Color(0xFFF59E0B);
      case 'entry_guard':
        return const Color(0xFF8B5CF6);
      case 'middle_relay':
        return const Color(0xFF06B6D4);
      default:
        return Colors.grey;
    }
  }

  IconData _getNetworkTypeIcon(String type) {
    switch (type) {
      case 'exit_node':
        return Icons.output;
      case 'bridge':
        return Icons.account_tree;
      case 'entry_guard':
        return Icons.input;
      case 'middle_relay':
        return Icons.swap_horiz;
      default:
        return Icons.device_hub;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0a0a0a),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xFF8B5CF6)),
              SizedBox(height: 16),
              Text('Initializing TOR Detection...', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
    }

    final totalDetections = torStats['total_detections'] ?? 0;
    final exitNodes = torStats['exit_node_detections'] ?? 0;
    final bridgeDetections = torStats['bridge_detections'] ?? 0;
    final relayDetections = torStats['relay_detections'] ?? 0;
    final blockedCount = torStats['blocked_count'] ?? 0;
    final activeConnections = torStats['active_connections'] ?? 0;
    final threatLevel = _calculateThreatLevel(activeConnections);  // Calculate dynamically
    final knownExitNodes = torStats['known_exit_nodes'] ?? 0;

    final bridgeProtocols = torStats['bridge_protocol_stats'] as Map<String, dynamic>? ?? {};
    final networkTypes = torStats['network_type_stats'] as Map<String, dynamic>? ?? {};

    return Scaffold(
      backgroundColor: const Color(0xFF0a0a0a),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.privacy_tip_outlined, color: Color(0xFF8B5CF6), size: 36),
                    SizedBox(width: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TOR Network Detection',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF8B5CF6),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Real-time monitoring of TOR networks, bridges & protocols',
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ],
                ),
                // Threat Level Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: _getThreatColor(threatLevel).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _getThreatColor(threatLevel), width: 2),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: _getThreatColor(threatLevel), size: 22),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'THREAT LEVEL',
                            style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            threatLevel,
                            style: TextStyle(
                              color: _getThreatColor(threatLevel),
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Stats Cards Row 1
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Total Detections',
                    '$totalDetections',
                    Icons.sensors,
                    const Color(0xFF8B5CF6),
                    'All TOR activity',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Exit Nodes',
                    '$exitNodes',
                    Icons.output,
                    const Color(0xFFEF4444),
                    'High risk exits',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Bridge Detections',
                    '$bridgeDetections',
                    Icons.account_tree,
                    const Color(0xFFF59E0B),
                    'Obfuscated bridges',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildStatCard(
                    'Blocked IPs',
                    '$blockedCount',
                    Icons.block,
                    const Color(0xFF10B981),
                    'Auto-blocked',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Stats Cards Row 2
            Row(
              children: [
                Expanded(
                  child: _buildInfoCard(
                    'Known Database',
                    '$knownExitNodes Exit Nodes',
                    Icons.storage,
                    const Color(0xFF06B6D4),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildInfoCard(
                    'Active Connections',
                    '$activeConnections Live',
                    Icons.link,
                    const Color(0xFF8B5CF6),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildInfoCard(
                    'Relay Detections',
                    '$relayDetections Relays',
                    Icons.swap_horiz,
                    const Color(0xFF6366F1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Main Content Area with Chart and Connection List
            Expanded(
              child: Row(
                children: [
                  // Left: Network Detection Chart
                  Expanded(
                    flex: 3,
                    child: _buildNetworkDetectionChart(),
                  ),
                  const SizedBox(width: 24),
                  // Right: Active Connections List  
                  Expanded(
                    flex: 2,
                    child: _buildActiveConnectionsPanel(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color, String subtitle) {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 28),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.trending_up, color: color, size: 16),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(color: color.withOpacity(0.7), fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Network Detection Chart (Similar to Dashboard)
  Widget _buildNetworkDetectionChart() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF8B5CF6).withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Chart Header with Filter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.show_chart, color: Color(0xFF8B5CF6), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'TOR Network Detection Timeline',
                    style: TextStyle(
                      color: Color(0xFF8B5CF6),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              // Legend
              Row(
                children: [
                  _buildLegendItem('Exit Nodes', const Color(0xFFEF4444)),
                  const SizedBox(width: 16),
                  _buildLegendItem('Bridges', const Color(0xFFF59E0B)),
                  const SizedBox(width: 16),
                  _buildLegendItem('Relays', const Color(0xFF06B6D4)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Real-time TOR activity monitoring',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: detectionHistory.isEmpty
                ? const Center(
                    child: Text(
                      'Waiting for TOR traffic...',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: _calculateMaxY(),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (value) => const FlLine(
                          color: Colors.white10,
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (value, meta) => Text(
                              value.toInt().toString(),
                              style: const TextStyle(color: Colors.grey, fontSize: 10),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            interval: 3,
                            getTitlesWidget: (value, meta) {
                              final idx = value.toInt();
                              if (idx < 0 || idx >= detectionHistory.length) {
                                return const SizedBox();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  detectionHistory[idx]['time'],
                                  style: const TextStyle(color: Colors.grey, fontSize: 10),
                                ),
                              );
                            },
                          ),
                        ),
                        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      borderData: FlBorderData(show: false),
                      lineBarsData: [
                        // Exit Nodes Line
                        LineChartBarData(
                          spots: detectionHistory.asMap().entries.map((entry) {
                            return FlSpot(
                              entry.key.toDouble(),
                              (entry.value['exit_nodes'] ?? 0).toDouble(),
                            );
                          }).toList(),
                          isCurved: true,
                          color: const Color(0xFFEF4444),
                          barWidth: 3,
                          dotData: const FlDotData(show: true),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFFEF4444).withOpacity(0.3),
                                const Color(0xFFEF4444).withOpacity(0.0),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                        // Bridges Line
                        LineChartBarData(
                          spots: detectionHistory.asMap().entries.map((entry) {
                            return FlSpot(
                              entry.key.toDouble(),
                              (entry.value['bridges'] ?? 0).toDouble(),
                            );
                          }).toList(),
                          isCurved: true,
                          color: const Color(0xFFF59E0B),
                          barWidth: 2.5,
                          dotData: const FlDotData(show: true),
                        ),
                        // Relays Line
                        LineChartBarData(
                          spots: detectionHistory.asMap().entries.map((entry) {
                            return FlSpot(
                              entry.key.toDouble(),
                              (entry.value['relays'] ?? 0).toDouble(),
                            );
                          }).toList(),
                          isCurved: true,
                          color: const Color(0xFF06B6D4),
                          barWidth: 2,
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

  // Active Connections Panel
  Widget _buildActiveConnectionsPanel() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.warning, color: Color(0xFFEF4444), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Active TOR Connections',
                    style: TextStyle(
                      color: Color(0xFFEF4444),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${connections.length}',
                  style: const TextStyle(
                    color: Color(0xFFEF4444),
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Live TOR network activity',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
          const SizedBox(height: 16),
          Expanded(child: _buildConnectionsList()),
        ],
      ),
    );
  }

  double _calculateMaxY() {
    if (detectionHistory.isEmpty) return 10;

    double maxVal = 0;
    for (var entry in detectionHistory) {
      final exitNodes = (entry['exit_nodes'] ?? 0).toDouble();
      final bridges = (entry['bridges'] ?? 0).toDouble();
      final relays = (entry['relays'] ?? 0).toDouble();
      final highest = [exitNodes, bridges, relays].reduce((a, b) => a > b ? a : b);
      if (highest > maxVal) maxVal = highest;
    }

    return maxVal == 0 ? 10 : maxVal * 1.3;
  }

  Widget _buildLegendItem(String label, Color color) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildConnectionsList() {
    if (connections.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, color: Color(0xFF10B981), size: 48),
            SizedBox(height: 16),
            Text(
              'No Active TOR Connections',
              style: TextStyle(
                color: Color(0xFF10B981),
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Network is clear',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: connections.length,
      itemBuilder: (context, index) {
        final conn = connections[index];
        final ip = conn['ip']?.toString() ?? 'Unknown IP';
        final detectionType = conn['detection_type']?.toString() ?? 'unknown';
        final count = conn['count'] ?? 1;
        final isBlocked = conn['blocked'] ?? false;
        final details = conn['details'] is Map ? conn['details'] as Map<String, dynamic> : <String, dynamic>{};
        final networkType = details['network_type']?.toString() ?? detectionType;
        final protocol = details['protocol']?.toString();
        final riskLevel = details['risk_level']?.toString() ?? details['threat_level']?.toString() ?? 'MEDIUM';
        final description = details['description']?.toString() ?? details['bridge_info']?.toString() ?? 'TOR Network Activity Detected';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0a0a0a),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isBlocked
                  ? const Color(0xFF10B981).withOpacity(0.3)
                  : _getNetworkTypeColor(networkType).withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        _getNetworkTypeIcon(networkType),
                        color: _getNetworkTypeColor(networkType),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        ip,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  if (isBlocked)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'BLOCKED',
                        style: TextStyle(
                          color: Color(0xFF10B981),
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Description
              Text(
                description,
                style: const TextStyle(color: Colors.white70, fontSize: 11),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),

              // Tags Row
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _getNetworkTypeColor(networkType).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      networkType.replaceAll('_', ' ').toUpperCase(),
                      style: TextStyle(
                        color: _getNetworkTypeColor(networkType),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _getThreatColor(riskLevel).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      riskLevel,
                      style: TextStyle(
                        color: _getThreatColor(riskLevel),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (protocol != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.account_tree, size: 8, color: Color(0xFFF59E0B)),
                          const SizedBox(width: 4),
                          Text(
                            protocol.toString().toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFFF59E0B),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),

              // Stats Row
              Row(
                children: [
                  const Icon(Icons.access_time, color: Colors.grey, size: 11),
                  const SizedBox(width: 4),
                  Text(
                    'Connections: $count',
                    style: const TextStyle(color: Colors.grey, fontSize: 10),
                  ),
                ],
              ),

              if (!isBlocked) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _blockIp(ip),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444).withOpacity(0.2),
                      foregroundColor: const Color(0xFFEF4444),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                        side: const BorderSide(color: Color(0xFFEF4444)),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.block, size: 14),
                        SizedBox(width: 6),
                        Text('Block Connection', style: TextStyle(fontSize: 12)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
