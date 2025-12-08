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
  Map<String, dynamic> groupedRules = {};
  List<Map<String, dynamic>> allRules = [];
  List<Map<String, dynamic>> filteredRules = [];
  String searchTerm = '';
  Timer? _pollTimer;
  String? _unblockingTarget;

  @override
  void initState() {
    super.initState();
    _fetch();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final res = await BackendService.instance.fetchBlockedIPs();
    if (res != null && mounted) {
      setState(() {
        groupedRules = res;
        _flattenRules();
      });
    }
  }

  void _flattenRules() {
    allRules = [];
    groupedRules.forEach((group, rules) {
      for (var rule in (rules as List)) {
        allRules.add({
          'target': rule['target'],
          'type': rule['type'],
          'group': group,
        });
      }
    });
    _filterRules();
  }

  void _filterRules() {
    if (searchTerm.isEmpty) {
      filteredRules = List.from(allRules);
    } else {
      filteredRules = allRules.where((rule) {
        final target = rule['target'].toString().toLowerCase();
        return target.contains(searchTerm.toLowerCase());
      }).toList();
    }
  }

  Future<void> _unblock(String target, String type) async {
    if (!mounted) return;
    setState(() => _unblockingTarget = target);

    final success = await BackendService.instance.unblockTarget(target, type);
    if (mounted) {
      setState(() => _unblockingTarget = null);
      if (success) {
        showToast(context, 'Unblocked $target');
        _fetch();
      } else {
        showToast(context, 'Failed to unblock $target');
      }
    }
  }

  void _showAddBlockDialog() {
    final targetController = TextEditingController();
    String mode = 'Single'; // 'Single' or 'Category'
    String selectedType = 'Domain';
    String selectedGroup = 'Custom Rule';
    String selectedCategory = 'Social Media';
    
    final groups = [
      'Custom Rule', 'Adult Content', 'Gambling', 'Social Media', 'Streaming', 'Gaming',
      'Malware', 'Phishing', 'Ads', 'Parental Control', 'Botnet', 'Cryptojacking',
      'C2 Server', 'Spam', 'Tor Exit Node', 'DDoS Source',
    ];

    final Map<String, List<String>> categoryDomains = {
      'Adult Content': ['pornhub.com', 'xvideos.com', 'xnxx.com', 'chaturbate.com'],
      'Gambling': ['bet365.com', 'pokerstars.com', '888casino.com', 'betway.com'],
      'Social Media': ['facebook.com', 'instagram.com', 'twitter.com', 'tiktok.com', 'linkedin.com', 'snapchat.com'],
      'Streaming': ['netflix.com', 'hulu.com', 'disneyplus.com', 'twitch.tv'],
      'Gaming': ['steampowered.com', 'epicgames.com', 'roblox.com', 'minecraft.net'],
    };

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: const [
              Icon(Icons.security, color: Colors.orange),
              SizedBox(width: 12),
              Text('Add to Blocklist', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Mode Selection
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey[800]!),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => mode = 'Single'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: mode == 'Single' ? Colors.orange.withOpacity(0.2) : null,
                              borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
                            ),
                            child: Center(child: Text('Single Target', style: TextStyle(color: mode == 'Single' ? Colors.orange : Colors.grey, fontWeight: FontWeight.bold))),
                          ),
                        ),
                      ),
                      Container(width: 1, height: 40, color: Colors.grey[800]),
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => mode = 'Category'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: mode == 'Category' ? Colors.orange.withOpacity(0.2) : null,
                              borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
                            ),
                            child: Center(child: Text('Category Bundle', style: TextStyle(color: mode == 'Category' ? Colors.orange : Colors.grey, fontWeight: FontWeight.bold))),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (mode == 'Single') ...[
                  // Type Selection (IP/Domain)
                  Row(
                    children: [
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text('Domain', style: TextStyle(color: Colors.white)),
                          value: 'Domain',
                          groupValue: selectedType,
                          activeColor: Colors.orange,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) => setState(() => selectedType = v!),
                        ),
                      ),
                      Expanded(
                        child: RadioListTile<String>(
                          title: const Text('IP', style: TextStyle(color: Colors.white)),
                          value: 'IP',
                          groupValue: selectedType,
                          activeColor: Colors.orange,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) => setState(() => selectedType = v!),
                        ),
                      ),
                    ],
                  ),
                  
                  // Target Input
                  TextField(
                    controller: targetController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: selectedType == 'IP' ? 'IP Address' : 'Domain Name',
                      labelStyle: const TextStyle(color: Colors.grey),
                      hintText: selectedType == 'IP' ? 'e.g., 192.168.1.5' : 'e.g., facebook',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colors.orange)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (selectedType == 'Domain')
                    const Text('Tip: Type "facebook" to block facebook.com', style: TextStyle(color: Colors.grey, fontSize: 11)),
                  
                  const SizedBox(height: 16),
                  // Group Dropdown
                  DropdownButtonFormField<String>(
                    value: selectedGroup,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Group',
                      labelStyle: const TextStyle(color: Colors.grey),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                    ),
                    items: groups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                    onChanged: (v) => setState(() => selectedGroup = v!),
                  ),
                ] else ...[
                  // Category Mode
                  const Text('Select a category to block all associated domains:', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedCategory,
                    dropdownColor: const Color(0xFF1E293B),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Category',
                      labelStyle: const TextStyle(color: Colors.grey),
                      filled: true,
                      fillColor: const Color(0xFF0F172A),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                    ),
                    items: categoryDomains.keys.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                    onChanged: (v) => setState(() => selectedCategory = v!),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Domains to be blocked:', style: TextStyle(color: Colors.orange[300], fontWeight: FontWeight.bold, fontSize: 12)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: (categoryDomains[selectedCategory] ?? []).map((d) => 
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(4)),
                              child: Text(d, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                            )
                          ).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              onPressed: () async {
                if (mode == 'Single') {
                  if (targetController.text.isNotEmpty) {
                    String target = targetController.text.trim();
                    // Auto-append .com if domain has no extension
                    if (selectedType == 'Domain' && !target.contains('.')) {
                      target = '$target.com';
                    }

                    final success = await BackendService.instance.blockTarget(
                      target,
                      selectedType,
                      selectedGroup,
                    );
                    if (mounted) {
                      if (success) {
                        showToast(context, 'Blocked $target');
                        _fetch();
                        Navigator.pop(ctx);
                      } else {
                        showToast(context, 'Failed to block.');
                      }
                    }
                  }
                } else {
                  // Category Mode
                  final domains = categoryDomains[selectedCategory] ?? [];
                  int count = 0;
                  for (var domain in domains) {
                    final success = await BackendService.instance.blockTarget(domain, 'Domain', selectedCategory);
                    if (success) count++;
                  }
                  if (mounted) {
                    showToast(context, 'Blocked $count domains in $selectedCategory');
                    _fetch();
                    Navigator.pop(ctx);
                  }
                }
              },
              child: Text(mode == 'Single' ? 'Block Target' : 'Block Category', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // bg-cyber-dark approx
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.block, color: Colors.orange, size: 32),
                        const SizedBox(width: 12),
                        const Text(
                          'Blocked IPs & Domains',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Manage blocked IP addresses, domains, and firewall rules',
                      style: TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.orange.withOpacity(0.5)),
                      ),
                      child: Text(
                        '${allRules.length} Targets Blocked',
                        style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: _showAddBlockDialog,
                      icon: const Icon(Icons.add, color: Colors.white),
                      label: const Text('Block site', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Stats Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange[900]!.withOpacity(0.2), Colors.orange[800]!.withOpacity(0.2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.5)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Total Blocked Targets', style: TextStyle(color: Colors.grey)),
                      const SizedBox(height: 8),
                      Text(
                        '${allRules.length}',
                        style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.orange),
                      ),
                    ],
                  ),
                  Icon(Icons.security, size: 80, color: Colors.orange.withOpacity(0.2)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Search
            TextField(
              onChanged: (val) {
                setState(() {
                  searchTerm = val;
                  _filterRules();
                });
              },
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFF1E293B), // slate-800
                hintText: 'Search blocked IPs or domains...',
                hintStyle: const TextStyle(color: Colors.grey),
                prefixIcon: const Icon(Icons.search, color: Colors.grey),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey[800]!),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: Colors.grey[800]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: Colors.orange),
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Grid
            if (filteredRules.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(48.0),
                  child: Column(
                    children: [
                      const Icon(Icons.check_circle_outline, size: 80, color: Colors.green),
                      const SizedBox(height: 16),
                      const Text('No Blocked Targets', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green)),
                      const SizedBox(height: 8),
                      Text(
                        searchTerm.isNotEmpty ? 'No targets match your search' : 'All targets are currently allowed',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 400,
                  childAspectRatio: 1.5,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: filteredRules.length,
                itemBuilder: (context, index) {
                  final rule = filteredRules[index];
                  final target = rule['target'];
                  final type = rule['type'];
                  final isUnblocking = _unblockingTarget == target;

                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.orange.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.withOpacity(0.2),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.block, color: Colors.orange),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    target,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.orangeAccent,
                                      fontFamily: 'monospace',
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    'Group: ${rule['group'] ?? 'Manual'}',
                                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: Colors.red.withOpacity(0.5)),
                              ),
                              child: Row(
                                children: const [
                                  Icon(Icons.error_outline, size: 14, color: Colors.red),
                                  SizedBox(width: 4),
                                  Text('Blocked', style: TextStyle(color: Colors.red, fontSize: 12)),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: isUnblocking ? null : () => _unblock(target, type),
                              icon: isUnblocking
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.green),
                                    )
                                  : const Icon(Icons.lock_open, size: 16, color: Colors.green),
                              label: Text(
                                isUnblocking ? 'Unblocking...' : 'Unblock',
                                style: const TextStyle(color: Colors.green),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.green),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),

            const SizedBox(height: 24),

            // Info Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Colors.blue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('About IP & DNS Blocking', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(
                          'IP addresses and Domains (DNS) are automatically blocked when malicious activity is detected. You can manually block/unblock IPs and Domains. Blocked targets are prevented from accessing your network resources.',
                          style: TextStyle(color: Colors.grey[400], fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
