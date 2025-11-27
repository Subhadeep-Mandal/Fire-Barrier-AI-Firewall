import 'dart:async';

import 'package:flutter/material.dart';

import '../services/backend.dart';

import '../utils/toast.dart';

class BlockedIPsPage extends StatefulWidget {
  const BlockedIPsPage({super.key});

  @override
  State<BlockedIPsPage> createState() => _BlockedIPsPageState();
}

class _BlockedIPsPageState extends State<BlockedIPsPage> {
  List<dynamic> blocked = [];
  List<dynamic> filteredBlocked = [];
  String _searchTerm = '';
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetch();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final res = await BackendService.instance.fetchBlockedIPs();
    if (res != null) {
      if (mounted) {
        setState(() {
          blocked = res['blocked_ips'] ?? [];
          _filterList();
        });
      }
    }
  }

  void _filterList() {
    if (_searchTerm.isEmpty) {
      filteredBlocked = List.from(blocked);
    } else {
      filteredBlocked = blocked.where((ip) => ip.toString().contains(_searchTerm)).toList();
    }
  }

  Future<void> _unblock(String ip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm unblock'),
        content: Text('Are you sure you want to unblock $ip?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Unblock')),
        ],
      ),
    );

    if (confirmed != true) return;

    showToast(context, 'Unblocking $ip...', success: true, duration: const Duration(seconds: 2));
    final ok = await BackendService.instance.unblockIP(ip);
    if (ok) {
      showToast(context, '✅ $ip has been unblocked', success: true);
      // refresh list
      await _fetch();
    } else {
      showToast(context, '❌ Failed to unblock $ip', success: false);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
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
              const Icon(Icons.block, color: Colors.orange, size: 32),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('Blocked IP Addresses', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.orange)),
                  Text('Manage blocked IP addresses and firewall rules', style: TextStyle(color: Colors.grey)),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.amber,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('${blocked.length} IPs Blocked', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
              )
            ],
          ),
          const SizedBox(height: 24),

          // Stats Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF1a1a1a), // Darker background
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total Blocked IPs', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 8),
                    Text('${blocked.length}', style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.orange)),
                  ],
                ),
                Icon(Icons.shield, size: 64, color: Colors.orange.withOpacity(0.2)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Search Bar
          TextField(
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Search blocked IP addresses...',
              hintStyle: const TextStyle(color: Colors.grey),
              prefixIcon: const Icon(Icons.search, color: Colors.grey),
              filled: true,
              fillColor: const Color(0xFF1a1a1a),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            ),
            onChanged: (val) {
              setState(() {
                _searchTerm = val;
                _filterList();
              });
            },
          ),
          const SizedBox(height: 24),

          // Main Content Area
          Expanded(
            child: filteredBlocked.isEmpty
                ? _buildEmptyState()
                : _buildListState(),
          ),
          
          const SizedBox(height: 24),

          // Footer Info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0d1b2a),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.blue),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('About IP Blocking', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text(
                        'IP addresses are automatically blocked when malicious activity is detected. You can manually unblock IPs if they were blocked by mistake. Blocked IPs are prevented from accessing your network resources.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.security, size: 64, color: Colors.green),
          const SizedBox(height: 16),
          const Text('No Blocked IPs', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green)),
          const SizedBox(height: 8),
          const Text('All IP addresses are currently allowed', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }

  Widget _buildListState() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1a1a1a),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.all(8),
        itemCount: filteredBlocked.length,
        separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade800),
        itemBuilder: (context, index) {
          final ip = filteredBlocked[index] as String;
          return ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.block, color: Colors.orange),
            ),
            title: Text(ip, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace')),
            subtitle: const Text('Auto-blocked on detection', style: TextStyle(color: Colors.grey)),
            trailing: ElevatedButton.icon(
              onPressed: () => _unblock(ip),
              icon: const Icon(Icons.check_circle_outline, size: 16),
              label: const Text('Unblock'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.withOpacity(0.2),
                foregroundColor: Colors.green,
                elevation: 0,
              ),
            ),
          );
        },
      ),
    );
  }
}
