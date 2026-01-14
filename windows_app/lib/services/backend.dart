import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

/// BackendService provides REST helpers and a WebSocket client
/// that match the frontend endpoints used by the React app.
///
/// REST endpoints used:
/// - GET  http://localhost:8000/api/stats
/// - GET  http://localhost:8000/api/threats
/// - GET  http://localhost:8000/api/blocked-ips
/// - POST http://localhost:8000/api/unblock-ip/:ip
///
/// WebSocket endpoint used:
/// - ws://localhost:8000/ws/events

class BackendService {
  BackendService._private();
  static final BackendService instance = BackendService._private();

  final String _baseUrl = 'http://localhost:8000';
  final String _wsUrl = 'ws://localhost:8000/ws/events';

  // --- REST helpers ---
  Future<Map<String, dynamic>?> fetchStats() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/stats')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('fetchStats error: $e');
    }
    return null;
  }

  Future<List<dynamic>?> fetchThreats() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/threats')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (e) {
      debugPrint('fetchThreats error: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchBlockedIPs() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/blocked-ips')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('fetchBlockedIPs error: $e');
    }
    return null;
  }

  // --- Virus Scanner Endpoints ---
  Future<List<dynamic>?> fetchScanHistory() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/scan/history')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (e) {
      debugPrint('fetchScanHistory error: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> scanFile(String path) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/scan/file'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'path': path}),
      ).timeout(const Duration(seconds: 30));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('scanFile error: $e');
    }
    return null;
  }

  // --- TOR Detection Endpoints ---
  Future<Map<String, dynamic>?> fetchTorStats() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/tor-stats')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('fetchTorStats error: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchTorConnections() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/tor-connections')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('fetchTorConnections error: $e');
    }
    return null;
  }

  Future<Map<String, dynamic>?> fetchTorBridges() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/tor-bridges')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('fetchTorBridges error: $e');
    }
    return null;
  }

  Future<bool> blockTorIp(String ip) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/block-tor-ip/$ip'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 5));
      
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        debugPrint('TOR Block Response: ${data['message']}');
        return data['success'] ?? false;
      }
      return false;
    } catch (e) {
      debugPrint('blockTorIp error: $e');
      return false;
    }
  }

  Future<List<dynamic>?> scanDirectory(String path) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/scan/directory'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'path': path}),
      ).timeout(const Duration(seconds: 60));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (e) {
      debugPrint('scanDirectory error: $e');
    }
    return null;
  }

  // --- Deception Logs ---
  Future<List<dynamic>?> fetchDeceptionLogs() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/deception/logs')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (e) {
      debugPrint('fetchDeceptionLogs error: $e');
    }
    return null;
  }

  // --- Access Control ---
  Future<bool> blockTarget(String target, String type, String group) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/block'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'target': target, 'type': type, 'group': group}),
      ).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('blockTarget error: $e');
      return false;
    }
  }

  Future<bool> unblockTarget(String target, String type) async {
    try {
      final res = await http.post(
        Uri.parse('$_baseUrl/api/unblock'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'target': target, 'type': type}),
      ).timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('unblockTarget error: $e');
      return false;
    }
  }

  Future<bool> unblockIP(String ip) async {
    try {
      final res = await http.post(Uri.parse('$_baseUrl/api/unblock-ip/$ip')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>?;
        return body != null && (body['success'] == true || body['ok'] == true);
      }
    } catch (e) {
      debugPrint('unblockIP error: $e');
    }
    return false;
  }

  Future<List<dynamic>?> fetchTrustScores() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/trust-scores')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (e) {
      debugPrint('fetchTrustScores error: $e');
    }
    return null;
  }

  Future<List<dynamic>?> fetchThreatLogs() async {
    try {
      final res = await http.get(Uri.parse('$_baseUrl/api/logs/threats')).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) return jsonDecode(res.body) as List<dynamic>;
    } catch (e) {
      debugPrint('fetchThreatLogs error: $e');
    }
    return null;
  }

  // --- WebSocket client ---
  WebSocketChannel? _channel;
  StreamSubscription? _channelSub;
  bool _closing = false;
  int _reconnectDelayMs = 1000;

  /// Connects to the backend websocket and calls [onEvent] for each parsed JSON message.
  /// Returns a handle that can be used to close the connection.
  void connectWebSocket(void Function(Map<String, dynamic> event) onEvent) {
    _closing = false;

    void _connect() {
      try {
        debugPrint('[WS] connecting to $_wsUrl');
        _channel = WebSocketChannel.connect(Uri.parse(_wsUrl));

        _channelSub = _channel!.stream.listen((msg) {
          try {
            if (msg is String) {
              final data = jsonDecode(msg) as Map<String, dynamic>;
              onEvent(data);
            }
          } catch (e) {
            debugPrint('[WS] message parse error: $e');
          }
        }, onDone: () {
          debugPrint('[WS] done');
          if (!_closing) {
            _scheduleReconnect(_connect);
          }
        }, onError: (err) {
          debugPrint('[WS] error: $err');
          if (!_closing) {
            _scheduleReconnect(_connect);
          }
        }, cancelOnError: true);

        // reset reconnect delay on successful connection
        _reconnectDelayMs = 1000;
      } catch (e) {
        debugPrint('[WS] connect failed: $e');
        _scheduleReconnect(_connect);
      }
    }

    _connect();
  }

  void _scheduleReconnect(void Function() connectFn) {
    final delay = Duration(milliseconds: _reconnectDelayMs);
    debugPrint('[WS] reconnecting in ${delay.inMilliseconds}ms');
    Future.delayed(delay, () {
      if (!_closing) connectFn();
    });
    _reconnectDelayMs = (_reconnectDelayMs * 2).clamp(1000, 30000);
  }

  /// Close the websocket connection.
  Future<void> closeWebSocket() async {
    _closing = true;
    try {
      await _channelSub?.cancel();
    } catch (_) {}
    try {
      await _channel?.sink.close();
    } catch (_) {}
    _channel = null;
    _channelSub = null;
  }
}
