import 'dart:async';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/backend.dart';

class VirusProtectionPage extends StatefulWidget {
  const VirusProtectionPage({super.key});

  @override
  State<VirusProtectionPage> createState() => _VirusProtectionPageState();
}

class _VirusProtectionPageState extends State<VirusProtectionPage> {
  bool isScanning = false;
  bool isRealTimeProtectionEnabled = true;
  List<dynamic> scanHistory = [];
  final TextEditingController _pathController = TextEditingController();
  Timer? _historyTimer;

  @override
  void initState() {
    super.initState();
    _fetchHistory();
    _historyTimer = Timer.periodic(const Duration(seconds: 5), (_) => _fetchHistory());
  }

  @override
  void dispose() {
    _historyTimer?.cancel();
    _pathController.dispose();
    super.dispose();
  }

  Future<void> _fetchHistory() async {
    final history = await BackendService.instance.fetchScanHistory();
    if (history != null && mounted) {
      setState(() {
        scanHistory = history.reversed.toList();
      });
    }
  }

  Future<void> _pickPath() async {
    // Show dialog to choose between File or Directory
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text('Select Scan Target', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.description, color: Colors.blueAccent),
              title: const Text('Pick File', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(ctx, 'file'),
            ),
            ListTile(
              leading: const Icon(Icons.folder, color: Colors.blueAccent),
              title: const Text('Pick Folder', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.pop(ctx, 'folder'),
            ),
          ],
        ),
      ),
    );

    if (choice == null) return;

    String? path;
    try {
      if (choice == 'file') {
        final result = await FilePicker.platform.pickFiles();
        if (result != null) {
          path = result.files.single.path;
        }
      } else {
        path = await FilePicker.platform.getDirectoryPath();
      }

      if (path != null && mounted) {
        setState(() {
          _pathController.text = path!;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error picking path: $e")),
        );
      }
    }
  }

  Future<void> _startScan({required bool isDirectory}) async {
    final path = _pathController.text.trim();
    if (path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid path.")),
      );
      return;
    }

    setState(() => isScanning = true);

    try {
      if (isDirectory) {
        final results = await BackendService.instance.scanDirectory(path);
        if (results != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Directory scan complete. ${results.length} files scanned.")),
          );
        } else if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Directory scan failed or returned no results.")),
          );
        }
      } else {
        final result = await BackendService.instance.scanFile(path);
        if (result != null && mounted) {
          _showResultDialog(result);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("File scan failed.")),
          );
        }
      }
      _fetchHistory();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
      }
    } finally {
      if (mounted) setState(() => isScanning = false);
    }
  }

  void _showResultDialog(Map<String, dynamic> result) {
    final isThreat = result['threat_found'] == true;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: Text(
          isThreat ? '🚨 THREAT DETECTED' : '✅ File Clean',
          style: TextStyle(color: isThreat ? Colors.redAccent : Colors.greenAccent),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('File: ${result['filename']}', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            if (isThreat) ...[
              Text('Threat: ${result['threat_name']}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              Text('Severity: ${result['severity']}', style: const TextStyle(color: Colors.white70)),
            ] else
              const Text('No threats found.', style: TextStyle(color: Colors.white70)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK', style: TextStyle(color: Colors.blueAccent)),
          ),
        ],
      ),
    );
  }

  void toggleRealTimeProtection(bool value) {
    setState(() {
      isRealTimeProtectionEnabled = value;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Real-time Protection ${value ? 'Enabled' : 'Disabled'}")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Virus & Threat Protection",
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 20),

          // Real-time Protection Toggle Card
          _buildProtectionCard(),
          const SizedBox(height: 20),

          // Manual Scan Card
          _buildManualScanCard(),
          const SizedBox(height: 20),

          const Text(
            "Scan History",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 10),

          // Scan History List
          Expanded(
            child: scanHistory.isEmpty
                ? const Center(
                    child: Text(
                      "No scan history available.",
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                : ListView.builder(
                    itemCount: scanHistory.length,
                    itemBuilder: (context, index) {
                      final scan = scanHistory[index];
                      final isThreat = scan['threat_found'] == true || scan['status'] == 'threat_found';
                      return Card(
                        color: const Color(0xFF1E293B),
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: isThreat ? Colors.red.withOpacity(0.5) : Colors.green.withOpacity(0.5),
                          ),
                        ),
                        child: ListTile(
                          leading: Icon(
                            isThreat ? Icons.warning_amber_rounded : Icons.check_circle_outline,
                            color: isThreat ? Colors.redAccent : Colors.greenAccent,
                            size: 30,
                          ),
                          title: Text(
                            scan['file_path'] ?? scan['filename'] ?? 'Unknown File',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                isThreat 
                                  ? "Threat: ${scan['threat_name'] ?? 'Unknown'}" 
                                  : "Status: Clean",
                                style: TextStyle(
                                  color: isThreat ? Colors.red[200] : Colors.green[200],
                                  fontSize: 12,
                                ),
                              ),
                              if (scan['timestamp'] != null)
                                Text(
                                  "Time: ${scan['timestamp']}",
                                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                                ),
                            ],
                          ),
                          trailing: isThreat
                              ? ElevatedButton(
                                  onPressed: () {
                                    // Placeholder for quarantine action
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.red.withOpacity(0.2),
                                    foregroundColor: Colors.redAccent,
                                    elevation: 0,
                                  ),
                                  child: const Text("Action"),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildProtectionCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.blueAccent.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blueAccent.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.shield_outlined, color: Colors.blueAccent, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Real-time Protection",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isRealTimeProtectionEnabled
                      ? "Your device is being monitored for threats."
                      : "Real-time protection is disabled.",
                  style: TextStyle(
                    color: isRealTimeProtectionEnabled ? Colors.greenAccent : Colors.redAccent,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: isRealTimeProtectionEnabled,
            onChanged: toggleRealTimeProtection,
            activeColor: Colors.blueAccent,
            activeTrackColor: Colors.blueAccent.withOpacity(0.3),
          ),
        ],
      ),
    );
  }

  Widget _buildManualScanCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Manual Scan",
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pathController,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: "Enter folder or file path...",
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: const Color(0xFF0F172A),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              prefixIcon: const Icon(Icons.search, color: Colors.white54),
              suffixIcon: IconButton(
                icon: const Icon(Icons.folder_open, color: Colors.blueAccent),
                onPressed: _pickPath,
                tooltip: "Pick file or folder",
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isScanning ? null : () => _startScan(isDirectory: false),
                  icon: isScanning
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.description),
                  label: const Text("Scan File"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blueAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: isScanning ? null : () => _startScan(isDirectory: true),
                  icon: isScanning
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.folder),
                  label: const Text("Scan Folder"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF334155),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

