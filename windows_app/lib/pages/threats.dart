import 'dart:async';

import 'package:flutter/material.dart';

import '../services/backend.dart';

class ThreatsPage extends StatefulWidget {
  const ThreatsPage({super.key});

  @override
  State<ThreatsPage> createState() => _ThreatsPageState();
}

class _ThreatsPageState extends State<ThreatsPage> {
  List<dynamic> threats = [];
  Map<String, dynamic> stats = {};
  String filter = 'all';
  String searchTerm = '';

  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final t = await BackendService.instance.fetchThreats();
    final s = await BackendService.instance.fetchStats();
    if (t != null) setState(() => threats = t);
    if (s != null) setState(() => stats = s);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  List<dynamic> get filteredThreats {
    return threats.where((threat) {
      final m = threat as Map<String, dynamic>;
      final method = (m['detection_method'] ?? '').toString();
      final matchesFilter = filter == 'all' ||
          (filter == 'ml' && (method == 'ML' || method == 'CNN' || method == 'LSTM' || method == 'IsolationForest')) ||
          (filter == 'rule' && (method.toLowerCase().contains('rule') || method == 'Signature')) ||
          (filter == 'blocked' && (m['blocked'] == true));

      final matchesSearch = searchTerm.isEmpty || (m['src_ip'] ?? '').toString().contains(searchTerm) || (m['dst_ip'] ?? '').toString().contains(searchTerm) || (m['type'] ?? '').toString().toLowerCase().contains(searchTerm.toLowerCase());

      return matchesFilter && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final totalThreats = stats['threats_detected'] ?? 0;
    final mlThreats = stats['ml_threats'] ?? 0;
    final blockedCount = stats['blocked_ips_count'] ?? 0;
    final ruleThreats = (totalThreats is int && mlThreats is int) ? totalThreats - mlThreats : 0;

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 32),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Threat Detection', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.redAccent)),
                  Text('Real-time threat monitoring and analysis', style: TextStyle(color: Colors.grey)),
                ],
              ),
              const Spacer(),
              _buildHeaderBadge('$totalThreats Active Threats', Colors.redAccent),
              const SizedBox(width: 12),
              _buildHeaderBadge('$mlThreats ML Detected', Colors.purpleAccent),
            ],
          ),
          const SizedBox(height: 24),

          // Stats Cards
          Row(
            children: [
              Expanded(child: _buildStatCard('Total Threats', '$totalThreats', Colors.redAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('ML Detected', '$mlThreats', Colors.purpleAccent)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Rule-Based', '$ruleThreats', Colors.orange)),
              const SizedBox(width: 16),
              Expanded(child: _buildStatCard('Blocked', '$blockedCount', Colors.green)),
            ],
          ),
          const SizedBox(height: 24),

          // Filter & Search
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1a1a1a),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                const Icon(Icons.filter_list, color: Colors.grey),
                const SizedBox(width: 12),
                const Text('Filter:', style: TextStyle(color: Colors.grey)),
                const SizedBox(width: 16),
                _buildFilterChip('All', 'all', Colors.cyan),
                const SizedBox(width: 8),
                _buildFilterChip('ML', 'ml', Colors.purpleAccent),
                const SizedBox(width: 8),
                _buildFilterChip('Rule-Based', 'rule', Colors.white),
                const SizedBox(width: 8),
                _buildFilterChip('Blocked', 'blocked', Colors.white),
                const Spacer(),
                SizedBox(
                  width: 300,
                  child: TextField(
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Search by IP or type...',
                      hintStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: const Icon(Icons.search, color: Colors.grey),
                      filled: true,
                      fillColor: const Color(0xFF0f1724),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                    onChanged: (v) => setState(() => searchTerm = v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Table Header
          Row(
            children: const [
              Icon(Icons.shield_outlined, color: Colors.redAccent, size: 20),
              SizedBox(width: 8),
              Text('Detected Threats', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),

          // Table Content
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1a1a1a),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: Column(
                children: [
                  // Table Header Row
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Row(
                      children: const [
                        Expanded(flex: 2, child: Text('Source IP', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                        Expanded(flex: 2, child: Text('Destination IP', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                        Expanded(flex: 1, child: Text('Port', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                        Expanded(flex: 1, child: Text('Type', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                        Expanded(flex: 1, child: Text('Size', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                        Expanded(flex: 1, child: Text('Detection', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                        Expanded(flex: 1, child: Text('Status', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold))),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white10),
                  // List
                  Expanded(
                    child: filteredThreats.isEmpty
                        ? const Center(child: Text('No threats found', style: TextStyle(color: Colors.grey)))
                        : ListView.separated(
                            itemCount: filteredThreats.length,
                            separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                            itemBuilder: (context, idx) {
                              final t = filteredThreats[idx] as Map<String, dynamic>;
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                                child: Row(
                                  children: [
                                    Expanded(flex: 2, child: Text(t['src_ip'] ?? 'N/A', style: const TextStyle(color: Colors.cyan, fontFamily: 'monospace'))),
                                    Expanded(flex: 2, child: Text(t['dst_ip'] ?? 'N/A', style: const TextStyle(color: Colors.cyan, fontFamily: 'monospace'))),
                                    Expanded(flex: 1, child: Text('${t['dst_port'] ?? t['src_port'] ?? '-'}', style: const TextStyle(color: Colors.redAccent))),
                                    Expanded(
                                      flex: 1, 
                                      child: Tooltip(
                                        message: t['details'] ?? 'No details',
                                        child: Text(t['type'] ?? 'TCP', style: const TextStyle(color: Colors.white)),
                                      )
                                    ),
                                    Expanded(flex: 1, child: Text('${t['size'] ?? 0} bytes', style: const TextStyle(color: Colors.grey))),
                                    Expanded(
                                      flex: 1,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2d1b1b),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: Colors.deepOrange.withOpacity(0.5)),
                                        ),
                                        child: Text(
                                          (t['detection_method'] ?? 'Rule').toString().toUpperCase().contains('ML') ? 'ML' : 'Rule',
                                          style: const TextStyle(color: Colors.deepOrange, fontSize: 10),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 1,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: (t['blocked'] == true) ? Colors.red.withOpacity(0.2) : Colors.amber.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: (t['blocked'] == true) ? Colors.red : Colors.amber),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon((t['blocked'] == true) ? Icons.block : Icons.warning, size: 12, color: (t['blocked'] == true) ? Colors.red : Colors.amber),
                                            const SizedBox(width: 4),
                                            Text(
                                              (t['blocked'] == true) ? 'Blocked' : 'Flagged',
                                              style: TextStyle(color: (t['blocked'] == true) ? Colors.red : Colors.amber, fontSize: 10),
                                            ),
                                          ],
                                        ),
                                      ),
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
        ],
      ),
    );
  }

  Widget _buildHeaderBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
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
          Text(value, style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value, Color color) {
    final isSelected = filter == value;
    return InkWell(
      onTap: () => setState(() => filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? color : Colors.grey.withOpacity(0.5)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? (value == 'rule' || value == 'blocked' ? Colors.black : Colors.white) : Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

