import 'dart:async';
import 'package:flutter/material.dart';
import '../services/backend_service.dart';

class ThreatsPage extends StatefulWidget {
  const ThreatsPage({super.key});

  @override
  State<ThreatsPage> createState() => _ThreatsPageState();
}

class _ThreatsPageState extends State<ThreatsPage> {
  List<dynamic> threats = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final t = await BackendService.instance.fetchThreats();
    if (mounted) setState(() => threats = t);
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
      body: threats.isEmpty
          ? Center(child: Text("No threats detected yet.", style: TextStyle(color: Colors.grey[400])))
          : isTablet
              ? GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 2.5,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: threats.length,
                  itemBuilder: (context, index) => _buildThreatCard(index),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: threats.length,
                  itemBuilder: (context, index) => _buildThreatCard(index),
                ),
    );
  }

  Widget _buildThreatCard(int index) {
    final threat = threats[index];
    final isHigh = threat['severity'] == 'High';
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isHigh ? Colors.redAccent.withValues(alpha: 0.3) : Colors.orangeAccent.withValues(alpha: 0.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ExpansionTile(
        collapsedIconColor: Colors.grey[400],
        iconColor: Colors.cyanAccent,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isHigh ? Colors.red.withValues(alpha: 0.1) : Colors.orange.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isHigh ? Icons.dangerous : Icons.warning,
            color: isHigh ? Colors.redAccent : Colors.orangeAccent,
          ),
        ),
        title: Text(
          threat['type'] ?? 'Unknown Threat',
          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        subtitle: Text(
          "${threat['src_ip']} • ${threat['detection_method']}",
          style: TextStyle(color: Colors.grey[400]),
        ),
        trailing: Text(
          threat['timestamp'].toString().split(' ')[1].substring(0, 8),
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Threat Details", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                const SizedBox(height: 4),
                Text(
                  threat['details'] ?? 'No additional details available.',
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.shield_outlined, size: 16, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(
                      "Status: ${threat['blocked'] ? 'Blocked' : 'Flagged'}", 
                      style: const TextStyle(color: Colors.grey)
                    ),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
