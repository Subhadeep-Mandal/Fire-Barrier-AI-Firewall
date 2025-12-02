import 'dart:async';
import 'dart:math';
import 'package:flutter/services.dart';
import 'package:installed_apps/installed_apps.dart';
import 'package:installed_apps/app_info.dart';

class BackendService {
  static final BackendService instance = BackendService._();
  BackendService._();

  static const platform = MethodChannel('com.firebarrier.vpn/control');
  
  // Simulated State
  int _totalPackets = 0;
  int _threatsDetected = 0;
  final List<Map<String, dynamic>> _threats = [];
  final List<Map<String, dynamic>> _blockedIPs = [];
  final List<Map<String, dynamic>> _trustScores = [];
  final List<Map<String, dynamic>> _scanHistory = [];
  
  // System Monitor State
  double _cpuUsage = 0.0;
  double _ramUsage = 0.0;
  final List<Map<String, dynamic>> _activeApps = [];

  // Stream controllers for real-time updates
  final _statsController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get statsStream => _statsController.stream;

  final _vpnStateController = StreamController<bool>.broadcast();
  Stream<bool> get vpnStateStream => _vpnStateController.stream;
  bool _isVpnActive = false;
  bool get isVpnActive => _isVpnActive;

  bool _isInitialized = false;

  void init() {
    if (_isInitialized) return;
    _isInitialized = true;

    // Simulate incoming traffic
    Timer.periodic(const Duration(seconds: 1), (timer) {
      _totalPackets += Random().nextInt(50) + 10;
      
      // Randomly generate a threat
      if (Random().nextInt(100) < 5) {
        _generateRandomThreat();
      }

      // Randomly update trust scores
      if (Random().nextInt(100) < 10) {
        _updateTrustScores();
      }

      // Update System Stats
      _cpuUsage = 10 + Random().nextInt(30).toDouble(); // 10-40%
      _ramUsage = 40 + Random().nextInt(20).toDouble(); // 40-60%
      
      _statsController.add({
        'total_packets': _totalPackets,
        'threats_detected': _threatsDetected,
        'blocked_ips_count': _blockedIPs.length,
        'ml_threats': _threats.where((t) => t['detection_method'] == 'ML').length,
      });
    });
    
    // Initialize some dummy trust scores
    _updateTrustScores();
    _initActiveApps();
  }

  Future<void> _initActiveApps() async {
    try {
      List<AppInfo> apps = await InstalledApps.getInstalledApps(
        withIcon: true,
        excludeSystemApps: false,
        excludeNonLaunchableApps: true,
      );

      _activeApps.clear();
      
      // Take first 15 apps to simulate active processes
      for (var app in apps.take(15)) {
        _activeApps.add({
          'name': app.name,
          'package': app.packageName,
          'icon_bytes': app.icon,
          'cpu': (Random().nextDouble() * 15).toStringAsFixed(1),
          'ram': (Random().nextInt(300) + 50),
          'network': '${Random().nextInt(500)} KB/s',
          'status': 'Allowed',
          'trust_score': 80 + Random().nextInt(20),
        });
      }
    } catch (e) {
      // Fallback if permission denied or error
      _activeApps.addAll([
        {'name': 'Chrome', 'icon': 'browser', 'cpu': 12.5, 'ram': 150, 'network': '1.2 MB/s', 'status': 'Allowed', 'trust_score': 95},
        {'name': 'System Kernel', 'icon': 'system', 'cpu': 1.5, 'ram': 200, 'network': '5 KB/s', 'status': 'Allowed', 'trust_score': 100},
      ]);
    }
  }

  void _updateTrustScores() {
    final ips = ['192.168.1.5', '10.0.0.2', '172.16.0.5', '192.168.1.100', '8.8.8.8'];
    _trustScores.clear();
    for (var ip in ips) {
      final score = Random().nextInt(100);
      String status = 'TRUSTED';
      if (score < 40) {
        status = 'UNTRUSTED';
      } else if (score < 80) {
        status = 'SUSPICIOUS';
      }
      
      _trustScores.add({
        'ip_address': ip,
        'score': score,
        'status': status
      });
    }
  }

  void _generateRandomThreat() {
    final types = [
      'DDoS', 'Port Scan', 'Malware', 'Phishing', 
      'SQL Injection', 'XSS', 'Command Injection', 'Slow Port Scan'
    ];
    final ips = ['192.168.1.55', '10.0.0.4', '45.33.22.11', '185.22.1.1'];
    
    final type = types[Random().nextInt(types.length)];
    String details = 'Detected malicious activity';
    String mitreId = 'T1000';
    
    // MITRE Mapping Simulation
    switch (type) {
      case 'SQL Injection': 
        details = 'UNION SELECT detected in payload';
        mitreId = 'T1190';
        break;
      case 'XSS':
        details = '<script> tag detected';
        mitreId = 'T1190';
        break;
      case 'Command Injection':
        details = 'cmd.exe execution attempt';
        mitreId = 'T1059';
        break;
      case 'Slow Port Scan':
        details = '15 ports scanned in 60s';
        mitreId = 'T1046';
        break;
      case 'DDoS':
        mitreId = 'T1498';
        break;
      case 'Phishing':
        mitreId = 'T1566';
        break;
    }

    final threat = {
      'id': DateTime.now().millisecondsSinceEpoch,
      'timestamp': DateTime.now().toString(),
      'src_ip': ips[Random().nextInt(ips.length)],
      'type': type,
      'severity': Random().nextBool() ? 'High' : 'Medium',
      'detection_method': ['ML', 'Signature', 'LSTM', 'CNN'][Random().nextInt(4)],
      'details': '$details [MITRE: $mitreId]',
      'blocked': true,
    };
    
    _threats.insert(0, threat);
    if (_threats.length > 50) _threats.removeLast();
    _threatsDetected++;
  }

  Future<Map<String, dynamic>> fetchStats() async {
    Map<String, int> distribution = {};
    for (var t in _threats) {
      distribution[t['type']] = (distribution[t['type']] ?? 0) + 1;
    }

    return {
      'total_packets': _totalPackets,
      'threats_detected': _threatsDetected,
      'blocked_ips_count': _blockedIPs.length,
      'ml_threats': _threats.where((t) => t['detection_method'] == 'ML').length,
      'threat_distribution': distribution,
    };
  }

  Future<List<dynamic>> fetchThreats() async {
    return _threats;
  }

  Future<List<dynamic>> fetchTrustScores() async {
    return _trustScores;
  }

  Future<Map<String, dynamic>> fetchBlockedIPs() async {
    // Group by category for the UI
    final Map<String, List<dynamic>> grouped = {};
    for (var ip in _blockedIPs) {
      final group = ip['group'] ?? 'Manual';
      if (!grouped.containsKey(group)) {
        grouped[group] = [];
      }
      grouped[group]!.add(ip);
    }
    return grouped;
  }

  Future<List<Map<String, dynamic>>> fetchScanHistory() async {
    return _scanHistory;
  }

  Future<Map<String, dynamic>> scanFile(String path) async {
    // Simulate scanning logic
    // In a real app, this would calculate hash and check against DB or use TFLite
    final filename = path.split('/').last;
    final isMalicious = filename.toLowerCase().contains('virus') || 
                        filename.toLowerCase().contains('malware') || 
                        Random().nextInt(10) > 8; // 10% chance of random detection
    
    final result = {
      'filename': filename,
      'filepath': path,
      'threat_found': isMalicious,
      'threat_name': isMalicious ? 'Trojan.Win32.Generic' : 'None',
      'severity': isMalicious ? 'High' : 'None',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
    
    _scanHistory.insert(0, result);
    return result;
  }

  Future<Map<String, dynamic>> fetchSystemStats() async {
    return {
      'cpu': _cpuUsage,
      'ram': _ramUsage,
      'apps': _activeApps,
    };
  }

  Future<bool> blockTarget(String target, String type, String group) async {
    // In a real app, send this to Native Layer via MethodChannel
    // await platform.invokeMethod('block', {'target': target});
    
    _blockedIPs.add({
      'target': target,
      'type': type,
      'group': group,
    });
    return true;
  }

  Future<bool> unblockTarget(String target, String type) async {
    _blockedIPs.removeWhere((element) => element['target'] == target);
    return true;
  }

  Future<void> startVPN() async {
    try {
      await platform.invokeMethod('startVPN');
      _isVpnActive = true;
      _vpnStateController.add(true);
    } on PlatformException catch (_) {
      // print("Failed to start VPN: ${e.message}");
    }
  }

  Future<void> stopVPN() async {
    try {
      await platform.invokeMethod('stopVPN');
      _isVpnActive = false;
      _vpnStateController.add(false);
    } on PlatformException catch (_) {
      // print("Failed to stop VPN: ${e.message}");
    }
  }
}
