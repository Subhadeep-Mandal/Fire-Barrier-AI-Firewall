import 'dart:async';
import 'package:flutter/material.dart';
import '../services/backend.dart';

class IntrusionDetectionPage extends StatefulWidget {
  const IntrusionDetectionPage({super.key});

  @override
  State<IntrusionDetectionPage> createState() => _IntrusionDetectionPageState();
}

class _IntrusionDetectionPageState extends State<IntrusionDetectionPage> {
  List<dynamic> deceptionLogs = [];
  Map<String, dynamic> stats = {};
  List<dynamic> threats = [];
  Timer? _pollTimer;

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
    final logs = await BackendService.instance.fetchDeceptionLogs();
    final s = await BackendService.instance.fetchStats();
    final t = await BackendService.instance.fetchThreats();
    
    if (mounted) {
      setState(() {
        if (logs != null) deceptionLogs = logs.reversed.toList();
        if (s != null) stats = s;
        if (t != null) threats = t;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Advanced Intrusion Detection'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Cards
            Row(
              children: [
                Expanded(
                  child: _StatusCard(
                    title: 'DoS Protection',
                    status: 'Active',
                    icon: Icons.speed,
                    color: Colors.orange,
                    description: 'Monitoring traffic volume & SYN floods',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatusCard(
                    title: 'Phishing Guard',
                    status: 'Active',
                    icon: Icons.phishing,
                    color: Colors.purple,
                    description: 'Scanning for suspicious domains & URLs',
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _StatusCard(
                    title: 'Deception Module',
                    status: 'Active',
                    icon: Icons.theater_comedy,
                    color: Colors.teal,
                    description: 'Honey ports (21, 23, 8080) deployed',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // LSTM and MITRE Side-by-Side with Increased Height
            SizedBox(
              height: 400,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // LSTM Sequential Detector (Left Half)
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1a1a1a),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.purple.withOpacity(0.3)),
                      ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.psychology, color: Colors.purple, size: 20),
                            const SizedBox(width: 8),
                            const Text(
                              'LSTM Sequential Detector',
                              style: TextStyle(
                                color: Colors.purple,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: (stats['lstm_trained'] == true ? Colors.green : Colors.orange).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                stats['lstm_trained'] == true ? 'TRAINED' : 'TRAINING',
                                style: TextStyle(
                                  color: stats['lstm_trained'] == true ? Colors.green : Colors.orange,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sequences: ${stats['lstm_sequences_collected'] ?? 0} / ${stats['lstm_sequences_needed'] ?? 20}',
                          style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (stats['lstm_sequences_collected'] ?? 0) / (stats['lstm_sequences_needed'] ?? 20).toDouble(),
                          backgroundColor: Colors.purple.withOpacity(0.2),
                          valueColor: const AlwaysStoppedAnimation<Color>(Colors.purple),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'LSTM Threats: ${stats['lstm_threats'] ?? 0}',
                          style: const TextStyle(color: Colors.purpleAccent, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Recent Sequences (Top 50)',
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: threats.isEmpty
                              ? const Center(
                                  child: Text(
                                    'No sequences collected yet',
                                    style: TextStyle(color: Colors.white54, fontSize: 12),
                                  ),
                                )
                              : ListView.builder(
                                  physics: const ClampingScrollPhysics(),
                                  itemCount: threats.take(50).length,
                                  itemBuilder: (context, index) {
                                    final threat = threats[index];
                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: Colors.purple.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: Colors.purple.withOpacity(0.2)),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(Icons.fiber_manual_record, color: Colors.purpleAccent, size: 8),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${threat['src_ip'] ?? 'N/A'} → ${threat['dst_ip'] ?? 'N/A'}',
                                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            threat['detection_method'] ?? '',
                                            style: const TextStyle(color: Colors.purpleAccent, fontSize: 10),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                // MITRE ATT&CK Detections (Right Half)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1a1a1a),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.cyan.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.security, color: Colors.cyan, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'MITRE ATT&CK Detections',
                              style: TextStyle(
                                color: Colors.cyan,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Threat Intelligence Framework',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _getMitreTopTactic(threats),
                          style: const TextStyle(color: Colors.cyanAccent, fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: threats.isEmpty
                              ? const Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.security, color: Colors.cyan, size: 48),
                                      SizedBox(height: 16),
                                      Text(
                                        'No MITRE Threats Detected',
                                        style: TextStyle(color: Colors.cyan, fontWeight: FontWeight.bold),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Framework monitoring active',
                                        style: TextStyle(color: Colors.white54, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.separated(
                                  physics: const ClampingScrollPhysics(),
                                  itemCount: threats.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                                  itemBuilder: (context, index) {
                                    final threat = threats[index];
                                    final mitreId = _extractMitreId(threat['details'] ?? '');
                                    return ListTile(
                                      dense: true,
                                      leading: const Icon(Icons.shield, color: Colors.cyan, size: 18),
                                      title: Text(
                                        '${threat['src_ip']} → ${threat['dst_ip']}',
                                        style: const TextStyle(fontSize: 13, color: Colors.white),
                                      ),
                                      subtitle: Text(
                                        threat['details'] ?? '',
                                        style: const TextStyle(fontSize: 10, color: Colors.white60),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: mitreId.isNotEmpty
                                          ? Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.cyan.withOpacity(0.2),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                mitreId,
                                                style: const TextStyle(
                                                  color: Colors.cyan,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            )
                                          : null,
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            ),
            const SizedBox(height: 32),

            // Deception Logs Section
            const Text(
              'Deception Events (Honey Port Hits)',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'These IPs attempted to connect to fake services and were fed false information.',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            
            Container(
              height: 350,
              decoration: BoxDecoration(
                color: const Color(0xFF1e293b),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white10),
              ),
              child: deceptionLogs.isEmpty
                  ? const Center(child: Text('No intrusion attempts detected yet.', style: TextStyle(color: Colors.white70)))
                  : ListView.separated(
                      itemCount: deceptionLogs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                      itemBuilder: (context, index) {
                        final log = deceptionLogs[index];
                        final date = DateTime.fromMillisecondsSinceEpoch(((log['timestamp'] ?? 0) * 1000).toInt());
                        return ListTile(
                          leading: const Icon(Icons.bug_report, color: Colors.tealAccent),
                          title: Text('${log['src_ip']} -> Port ${log['port']}'),
                          subtitle: Text('${log['action']} • ${log['details']}'),
                          trailing: Text(
                            '${date.hour}:${date.minute}:${date.second}',
                            style: const TextStyle(color: Colors.white54),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _extractMitreId(String details) {
    final regex = RegExp(r'\[MITRE: (T\d+)\]');
    final match = regex.firstMatch(details);
    return match?.group(1) ?? '';
  }

  String _getMitreTopTactic(List<dynamic> threats) {
    if (threats.isEmpty) return 'No threats detected';
    
    final tactics = <String>{};
    for (var threat in threats.take(10)) {
      final details = threat['details'] ?? '';
      if (details.contains('T1498')) tactics.add('Impact');
      if (details.contains('T1046')) tactics.add('Discovery');
      if (details.contains('T1190')) tactics.add('Initial Access');
      if (details.contains('T1059')) tactics.add('Execution');
      if (details.contains('T1566')) tactics.add('Phishing');
    }
    
    if (tactics.isEmpty) return 'No MITRE mapping';
    return 'Top Tactic: ${tactics.first}';
  }
}

class _StatusCard extends StatelessWidget {
  final String title;
  final String status;
  final IconData icon;
  final Color color;
  final String description;

  const _StatusCard({
    required this.title,
    required this.status,
    required this.icon,
    required this.color,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1e293b),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 28),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(description, style: const TextStyle(fontSize: 12, color: Colors.white60)),
        ],
      ),
    );
  }
}
