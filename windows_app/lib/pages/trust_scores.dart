import 'dart:async';
import 'package:flutter/material.dart';
import '../services/backend.dart';

class TrustScoresPage extends StatefulWidget {
  const TrustScoresPage({super.key});

  @override
  State<TrustScoresPage> createState() => _TrustScoresPageState();
}

class _TrustScoresPageState extends State<TrustScoresPage> {
  List<dynamic> trustScores = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchScores();
    _pollTimer =
        Timer.periodic(const Duration(seconds: 3), (_) => _fetchScores());
  }

  Future<void> _fetchScores() async {
    final scores = await BackendService.instance.fetchTrustScores();
    if (scores != null && mounted) {
      setState(() {
        trustScores = scores;
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Color _getScoreColor(double score) {
    if (score >= 80) return Colors.green;
    if (score >= 50) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(Icons.verified_user, color: Colors.amber, size: 32),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Zero Trust Scores', style: TextStyle(fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.amber)),
                  Text('Real-time trust scoring and access control',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.withOpacity(0.5)),
                ),
                child: Text('${trustScores.length} Active Scores',
                    style: const TextStyle(
                        color: Colors.amber, fontWeight: FontWeight.bold)),
              )
            ],
          ),
          const SizedBox(height: 24),

          // Stats Cards
          Row(
            children: [
              Expanded(child: _buildStatCard('Trusted IPs', '${trustScores
                  .where((s) => (s['score'] ?? 0) >= 80)
                  .length}', Colors.green)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Suspicious', '${trustScores
                  .where((s) =>
              (s['score'] ?? 0) >= 50 && (s['score'] ?? 0) < 80)
                  .length}', Colors.orange)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Untrusted', '${trustScores
                  .where((s) => (s['score'] ?? 0) < 50)
                  .length}', Colors.red)),
            ],
          ),
          const SizedBox(height: 24),

          // List Header
          Row(
            children: const [
              Icon(Icons.list_alt, color: Colors.amber, size: 20),
              SizedBox(width: 8),
              Text('Trust Score Registry', style: TextStyle(
                  color: Colors.amber, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),

          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1a1a1a),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: trustScores.isEmpty
                  ? const Center(child: Text("No active trust scores found.",
                  style: TextStyle(color: Colors.grey)))
                  : ListView.separated(
                padding: const EdgeInsets.all(8),
                itemCount: trustScores.length,
                separatorBuilder: (_, __) =>
                const Divider(height: 1, color: Colors.white10),
                itemBuilder: (context, index) {
                  final item = trustScores[index];
                  final score = (item['score'] ?? 0).toDouble();
                  final status = item['status'] ?? 'UNKNOWN';
                  final ip = item['ip_address'] ?? 'N/A';
                  final color = _getScoreColor(score);

                  return ListTile(
                    leading: Container(
                      width: 50,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.2),
                        shape: BoxShape.circle,
                        border: Border.all(color: color),
                      ),
                      child: Text(
                        score.toInt().toString(),
                        style: TextStyle(color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 18),
                      ),
                    ),
                    title: Text(ip, style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                        fontSize: 16)),
                    subtitle: Row(
                      children: [
                        Icon(status == 'TRUSTED' ? Icons.check_circle : Icons
                            .warning, size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text("Status: $status", style: const TextStyle(
                            color: Colors.grey)),
                      ],
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: color.withOpacity(0.3)),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(color: color,
                            fontWeight: FontWeight.bold,
                            fontSize: 12),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, Color color) {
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
          Text(value, style: TextStyle(
              fontSize: 32, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }
}
