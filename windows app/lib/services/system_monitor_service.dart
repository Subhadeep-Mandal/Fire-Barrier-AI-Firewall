import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

class SystemMonitorService extends ChangeNotifier {
  SystemMonitorService._private();
  static final SystemMonitorService instance = SystemMonitorService._private();

  // Stats
  double cpuUsage = 0.0;
  double memoryUsage = 0.0;
  String totalMemory = "0 GB";
  String freeMemory = "0 GB";
  int processCount = 0;
  
  // Process Data
  List<Map<String, dynamic>> processes = [];
  
  Timer? _timer;
  bool _isMonitoring = false;

  void startMonitoring() {
    if (_isMonitoring) return;
    _isMonitoring = true;
    _fetchSystemData(); // Initial fetch
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchSystemData());
  }

  void stopMonitoring() {
    _timer?.cancel();
    _isMonitoring = false;
  }

  Future<void> _fetchSystemData() async {
    await Future.wait([
      _fetchProcesses(),
      _fetchSystemStats(),
    ]);
    notifyListeners();
  }

  Future<void> _fetchSystemStats() async {
    try {
      // CPU
      final cpuResult = await Process.run('wmic', ['cpu', 'get', 'loadpercentage', '/Value']);
      if (cpuResult.exitCode == 0) {
        final match = RegExp(r'LoadPercentage=(\d+)').firstMatch(cpuResult.stdout.toString());
        if (match != null) cpuUsage = double.parse(match.group(1)!);
      }

      // Memory
      final memResult = await Process.run('wmic', ['OS', 'get', 'FreePhysicalMemory,TotalVisibleMemorySize', '/Value']);
      if (memResult.exitCode == 0) {
        final output = memResult.stdout.toString();
        final totalMatch = RegExp(r'TotalVisibleMemorySize=(\d+)').firstMatch(output);
        final freeMatch = RegExp(r'FreePhysicalMemory=(\d+)').firstMatch(output);

        if (totalMatch != null && freeMatch != null) {
          final totalKb = double.parse(totalMatch.group(1)!);
          final freeKb = double.parse(freeMatch.group(1)!);
          final usedKb = totalKb - freeKb;
          memoryUsage = (usedKb / totalKb) * 100;
          totalMemory = "${(totalKb / 1024 / 1024).toStringAsFixed(1)} GB";
          freeMemory = "${(freeKb / 1024 / 1024).toStringAsFixed(1)} GB";
        }
      }
    } catch (e) {
      debugPrint('Error fetching system stats: $e');
    }
  }

  Future<void> _fetchProcesses() async {
    try {
      final result = await Process.run('tasklist', ['/FO', 'CSV', '/NH']);
      if (result.exitCode == 0) {
        final lines = result.stdout.toString().split('\r\n');
        final List<Map<String, dynamic>> newProcesses = [];
        
        for (var line in lines) {
          if (line.trim().isEmpty) continue;
          // CSV parsing logic (simplified)
          final parts = line.split('","');
          if (parts.length >= 5) {
            final name = parts[0].replaceAll('"', '');
            final pid = parts[1];
            final memStr = parts[4].replaceAll('"', '').replaceAll(' K', '').replaceAll(',', '');
            final mem = (int.tryParse(memStr) ?? 0) / 1024; // MB

            newProcesses.add({
              'name': name,
              'pid': pid,
              'memory': mem,
              'cpu': 0.0, // Placeholder as tasklist doesn't give CPU
              'status': 'Running'
            });
          }
        }
        
        processes = newProcesses;
        processCount = processes.length;
      }
    } catch (e) {
      debugPrint('Error fetching processes: $e');
    }
  }
}
