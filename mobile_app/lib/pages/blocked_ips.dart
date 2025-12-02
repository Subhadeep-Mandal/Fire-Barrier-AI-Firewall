import 'package:flutter/material.dart';
import '../services/backend_service.dart';

class BlockedIPsPage extends StatefulWidget {
  const BlockedIPsPage({super.key});

  @override
  State<BlockedIPsPage> createState() => _BlockedIPsPageState();
}

class _BlockedIPsPageState extends State<BlockedIPsPage> {
  Map<String, List<dynamic>> groupedRules = {};
  Map<String, List<dynamic>> filteredRules = {};
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final res = await BackendService.instance.fetchBlockedIPs();
    if (mounted) {
      setState(() {
        groupedRules = Map<String, List<dynamic>>.from(res);
        _filterRules();
      });
    }
  }

  void _filterRules() {
    final query = _searchController.text.toLowerCase();
    if (query.isEmpty) {
      filteredRules = Map.from(groupedRules);
    } else {
      filteredRules = {};
      groupedRules.forEach((key, value) {
        final matches = value.where((rule) =>
        rule['target'].toString().toLowerCase().contains(query) ||
            key.toLowerCase().contains(query)
        ).toList();
        if (matches.isNotEmpty) {
          filteredRules[key] = matches;
        }
      });
    }
  }

  void _showAddDialog() {
    final targetController = TextEditingController();
    String mode = 'Single'; // 'Single' or 'Category'
    String selectedType = 'Domain';
    String selectedGroup = 'Custom Rule';
    String selectedCategory = 'Social Media';

    final groups = [
      'Custom Rule',
      'Adult Content',
      'Gambling',
      'Social Media',
      'Streaming',
      'Gaming',
      'Malware',
      'Phishing',
      'Ads',
      'Parental Control',
      'Botnet',
      'Cryptojacking',
      'C2 Server',
      'Spam',
      'Tor Exit Node',
      'DDoS Source',
    ];

    final Map<String, List<String>> categoryDomains = {
      'Adult Content': [
        'pornhub.com',
        'xvideos.com',
        'xnxx.com',
        'chaturbate.com'
      ],
      'Gambling': [
        'bet365.com',
        'pokerstars.com',
        '888casino.com',
        'betway.com'
      ],
      'Social Media': [
        'facebook.com',
        'instagram.com',
        'twitter.com',
        'tiktok.com',
        'linkedin.com',
        'snapchat.com'
      ],
      'Streaming': ['netflix.com', 'hulu.com', 'disneyplus.com', 'twitch.tv'],
      'Gaming': [
        'steampowered.com',
        'epicgames.com',
        'roblox.com',
        'minecraft.net'
      ],
    };

    showDialog(
      context: context,
      builder: (ctx) =>
          StatefulBuilder(
            builder: (context, setState) =>
                AlertDialog(
                  backgroundColor: const Color(0xFF1E293B),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  title: Row(
                    children: const [
                      Icon(Icons.security, color: Colors.orange),
                      SizedBox(width: 12),
                      Text('Add to Blocklist',
                          style: TextStyle(color: Colors.white)),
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
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    decoration: BoxDecoration(
                                      color: mode == 'Single' ? Colors.orange
                                          .withValues(alpha: 0.2) : null,
                                      borderRadius: const BorderRadius
                                          .horizontal(left: Radius.circular(7)),
                                    ),
                                    child: Center(child: Text('Single Target',
                                        style: TextStyle(
                                            color: mode == 'Single' ? Colors
                                                .orange : Colors.grey,
                                            fontWeight: FontWeight.bold))),
                                  ),
                                ),
                              ),
                              Container(width: 1,
                                  height: 40,
                                  color: Colors.grey[800]),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => mode = 'Category'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 10),
                                    decoration: BoxDecoration(
                                      color: mode == 'Category' ? Colors.orange
                                          .withValues(alpha: 0.2) : null,
                                      borderRadius: const BorderRadius
                                          .horizontal(
                                          right: Radius.circular(7)),
                                    ),
                                    child: Center(child: Text('Category Bundle',
                                        style: TextStyle(
                                            color: mode == 'Category' ? Colors
                                                .orange : Colors.grey,
                                            fontWeight: FontWeight.bold))),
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
                                  title: const Text('Domain',
                                      style: TextStyle(color: Colors.white)),
                                  value: 'Domain',
                                  groupValue: selectedType,
                                  activeColor: Colors.orange,
                                  contentPadding: EdgeInsets.zero,
                                  onChanged: (v) =>
                                      setState(() => selectedType = v!),
                                ),
                              ),
                              Expanded(
                                child: RadioListTile<String>(
                                  title: const Text('IP',
                                      style: TextStyle(color: Colors.white)),
                                  value: 'IP',
                                  groupValue: selectedType,
                                  activeColor: Colors.orange,
                                  contentPadding: EdgeInsets.zero,
                                  onChanged: (v) =>
                                      setState(() => selectedType = v!),
                                ),
                              ),
                            ],
                          ),

                          // Target Input
                          TextField(
                            controller: targetController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: selectedType == 'IP'
                                  ? 'IP Address'
                                  : 'Domain Name',
                              labelStyle: const TextStyle(color: Colors.grey),
                              hintText: selectedType == 'IP'
                                  ? 'e.g., 192.168.1.5'
                                  : 'e.g., facebook',
                              hintStyle: TextStyle(color: Colors.grey[600]),
                              filled: true,
                              fillColor: const Color(0xFF0F172A),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none),
                              focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(
                                      color: Colors.orange)),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Group Selection
                          DropdownButtonFormField<String>(
                            value: selectedGroup,
                            dropdownColor: const Color(0xFF0F172A),
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Group / Category',
                              labelStyle: const TextStyle(color: Colors.grey),
                              filled: true,
                              fillColor: const Color(0xFF0F172A),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide.none),
                            ),
                            items: groups.map((g) =>
                                DropdownMenuItem(value: g, child: Text(g)))
                                .toList(),
                            onChanged: (v) =>
                                setState(() => selectedGroup = v!),
                          ),
                        ] else
                          ...[
                            // Category Bundle Mode
                            const Text(
                              "Block entire categories of websites instantly.",
                              style: TextStyle(color: Colors.grey),
                            ),
                            const SizedBox(height: 16),
                            DropdownButtonFormField<String>(
                              value: selectedCategory,
                              dropdownColor: const Color(0xFF0F172A),
                              style: const TextStyle(color: Colors.white),
                              decoration: InputDecoration(
                                labelText: 'Select Category',
                                labelStyle: const TextStyle(color: Colors.grey),
                                filled: true,
                                fillColor: const Color(0xFF0F172A),
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none),
                              ),
                              items: categoryDomains.keys.map((c) =>
                                  DropdownMenuItem(value: c, child: Text(c)))
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => selectedCategory = v!),
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.orange
                                    .withValues(alpha: 0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text("Includes:", style: TextStyle(
                                      color: Colors.orange,
                                      fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 4),
                                  Text(
                                    categoryDomains[selectedCategory]!.join(
                                        ", "),
                                    style: TextStyle(
                                        color: Colors.grey[300], fontSize: 12),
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
                      child: const Text(
                          "Cancel", style: TextStyle(color: Colors.grey)),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange),
                      onPressed: () async {
                        if (mode == 'Single') {
                          if (targetController.text.isNotEmpty) {
                            await BackendService.instance.blockTarget(
                                targetController.text,
                                selectedType,
                                selectedGroup
                            );
                          }
                        } else {
                          // Block all in category
                          final domains = categoryDomains[selectedCategory]!;
                          for (var domain in domains) {
                            await BackendService.instance.blockTarget(
                                domain, 'Domain', selectedCategory);
                          }
                        }
                        _fetch();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text("Add Block Rule", style: TextStyle(
                          color: Colors.black, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery
        .of(context)
        .size;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddDialog,
        backgroundColor: Colors.cyanAccent,
        foregroundColor: Colors.black,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() => _filterRules()),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: "Search blocked IPs or domains...",
                hintStyle: TextStyle(color: Colors.grey[400]),
                prefixIcon: const Icon(Icons.search, color: Colors.cyanAccent),
                filled: true,
                fillColor: const Color(0xFF1A233A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // Content
          Expanded(
            child: filteredRules.isEmpty
                ? Center(child: Text("No active firewall rules found.",
                style: TextStyle(color: Colors.grey[400])))
                : isTablet
                ? GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.3,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: filteredRules.length,
              itemBuilder: (context, index) {
                final entry = filteredRules.entries.elementAt(index);
                return _buildGroupCard(entry.key, entry.value);
              },
            )
                : ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: filteredRules.entries.map((entry) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(
                        entry.key,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.cyanAccent,
                        ),
                      ),
                    ),
                    ...entry.value.map((rule) => _buildRuleItem(rule)),
                    const SizedBox(height: 16),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupCard(String title, List<dynamic> rules) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.cyanAccent,
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.builder(
              itemCount: rules.length,
              itemBuilder: (context, i) {
                return _buildRuleItem(rules[i], isCard: true);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleItem(dynamic rule, {bool isCard = false}) {
    return Container(
      margin: EdgeInsets.only(bottom: isCard ? 0 : 8),
      decoration: isCard ? null : BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        contentPadding: isCard ? EdgeInsets.zero : null,
        leading: isCard
            ? Icon(
          rule['type'] == 'IP' ? Icons.computer : Icons.public,
          color: Colors.redAccent,
          size: 20,
        )
            : Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: 0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            rule['type'] == 'IP' ? Icons.computer : Icons.public,
            color: Colors.redAccent,
          ),
        ),
        title: Text(
          rule['target'],
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
              fontSize: isCard ? 14 : 16
          ),
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: isCard ? null : Text(
          rule['type'],
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        trailing: IconButton(
          icon: Icon(
              Icons.delete_outline, color: Colors.grey, size: isCard ? 20 : 24),
          onPressed: () async {
            await BackendService.instance.unblockTarget(
                rule['target'], rule['type']);
            _fetch();
          },
        ),
      ),
    );
  }
}