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
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchLogs();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchLogs());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchLogs() async {
    final logs = await BackendService.instance.fetchDeceptionLogs();
    if (logs != null && mounted) {
      setState(() {
        deceptionLogs = logs.reversed.toList();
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
              height: 400,
              decoration: BoxDecoration(
                color: const Color(0xFF1e293b),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white10),
              ),
              child: deceptionLogs.isEmpty
                  ? const Center(child: Text('No intrusion attempts detected yet.'))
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
