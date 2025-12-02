import 'dart:async';
import 'package:flutter/material.dart';
import '../services/backend_service.dart';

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
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchScores());
  }

  Future<void> _fetchScores() async {
    final scores = await BackendService.instance.fetchTrustScores();
    if (mounted) {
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

  Color _getScoreColor(int score) {
    if (score >= 80) return Colors.green;
    if (score >= 50) return Colors.orange;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Summary Cards
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(child: _buildSummaryCard('Trusted', Colors.greenAccent, (s) => s >= 80)),
                const SizedBox(width: 12),
                Expanded(child: _buildSummaryCard('Suspicious', Colors.orangeAccent, (s) => s >= 50 && s < 80)),
                const SizedBox(width: 12),
                Expanded(child: _buildSummaryCard('Untrusted', Colors.redAccent, (s) => s < 50)),
              ],
            ),
          ),
          
          // List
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
                    itemCount: trustScores.length,
                    itemBuilder: (context, index) => _buildScoreCard(index),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: trustScores.length,
                    itemBuilder: (context, index) => _buildScoreCard(index),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildScoreCard(int index) {
    final item = trustScores[index];
    final score = item['score'] as int;
    final color = _getScoreColor(score);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        leading: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: score / 100,
              backgroundColor: Colors.grey[800],
              color: color,
            ),
            Text(
              "$score",
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
            ),
          ],
        ),
        title: Text(item['ip_address'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        subtitle: Text("Status: ${item['status']}", style: TextStyle(color: Colors.grey[400])),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Text(
            "$score/100",
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(String title, Color color, bool Function(int) filter) {
    final count = trustScores.where((s) => filter(s['score'] as int)).length;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(count.toString(), style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey[400])),
        ],
      ),
    );
  }
}
