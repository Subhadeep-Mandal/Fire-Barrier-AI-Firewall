import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/backend_service.dart';

class VirusProtectionPage extends StatefulWidget {
  const VirusProtectionPage({super.key});

  @override
  State<VirusProtectionPage> createState() => _VirusProtectionPageState();
}

class _VirusProtectionPageState extends State<VirusProtectionPage> {
  bool _isScanning = false;
  List<Map<String, dynamic>> _scanHistory = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final history = await BackendService.instance.fetchScanHistory();
    if (mounted) setState(() => _scanHistory = history);
  }

  Future<void> _pickAndScanFile() async {
    // Request permissions first
    var status = await Permission.storage.status;
    if (!status.isGranted) {
      await Permission.storage.request();
    }

    FilePickerResult? result = await FilePicker.platform.pickFiles();

    if (result != null) {
      File file = File(result.files.single.path!);
      _startScan(file);
    }
  }

  Future<void> _startScan(File file) async {
    setState(() => _isScanning = true);

    // Simulate scan delay
    await Future.delayed(const Duration(seconds: 2));

    final result = await BackendService.instance.scanFile(file.path);
    
    if (mounted) {
      setState(() {
        _isScanning = false;
        _scanHistory.insert(0, result);
      });
      
      if (result['threat_found']) {
        _showThreatDialog(result);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("File is safe"), backgroundColor: Colors.green),
        );
      }
    }
  }

  void _showThreatDialog(Map<String, dynamic> result) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Threat Detected!", style: TextStyle(color: Colors.red)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning, color: Colors.red, size: 60),
            const SizedBox(height: 16),
            Text("File: ${result['filename']}"),
            Text("Threat: ${result['threat_name']}"),
            Text("Severity: ${result['severity']}"),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Ignore (Not Recommended)"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              // In a real app, delete the file here
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("File quarantined")),
              );
            },
            child: const Text("Quarantine"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isTablet = size.width > 600;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Scan Area
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1A233A),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.cyanAccent.withValues(alpha: 0.3)),
              boxShadow: [
                BoxShadow(
                  color: Colors.cyanAccent.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _isScanning ? null : _pickAndScanFile,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      color: _isScanning ? Colors.grey[800] : Colors.cyanAccent.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _isScanning ? Colors.grey : Colors.cyanAccent,
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: _isScanning
                          ? const CircularProgressIndicator(color: Colors.cyanAccent)
                          : const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search, size: 40, color: Colors.cyanAccent),
                                SizedBox(height: 8),
                                Text("SCAN FILE", style: TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
                              ],
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _isScanning ? "Scanning..." : "Tap to scan a specific file",
                  style: TextStyle(color: Colors.grey[400]),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // History Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const Icon(Icons.history, color: Colors.grey),
                const SizedBox(width: 8),
                Text("Scan History", style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white)),
              ],
            ),
          ),
          
          const SizedBox(height: 8),
          
          // List
          Expanded(
            child: isTablet
              ? GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 4.0,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _scanHistory.length,
                  itemBuilder: (context, index) => _buildHistoryItem(index),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _scanHistory.length,
                  itemBuilder: (context, index) => _buildHistoryItem(index),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(int index) {
    final item = _scanHistory[index];
    final isThreat = item['threat_found'] == true;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A233A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: ListTile(
        leading: Icon(
          isThreat ? Icons.bug_report : Icons.check_circle,
          color: isThreat ? Colors.redAccent : Colors.greenAccent,
        ),
        title: Text(item['filename'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        subtitle: Text(
          isThreat ? "${item['threat_name']} (${item['severity']})" : "Safe",
          style: TextStyle(color: isThreat ? Colors.redAccent : Colors.greenAccent),
        ),
        trailing: Text(
          _formatDate(item['timestamp']),
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
      ),
    );
  }

  String _formatDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return "${date.hour}:${date.minute}";
  }
}
