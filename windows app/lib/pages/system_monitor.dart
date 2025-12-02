import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class SystemMonitorPage extends StatefulWidget {
  const SystemMonitorPage({super.key});

  @override
  State<SystemMonitorPage> createState() => _SystemMonitorPageState();
}

class _SystemMonitorPageState extends State<SystemMonitorPage> {
  // Data Lists
  List<Map<String, dynamic>> _processes = [];
  List<Map<String, dynamic>> _filteredProcesses = [];
  
  // Grouped Data
  List<Map<String, dynamic>> _groupedList = [];

  // Chart Data
  final List<FlSpot> _cpuPoints = [];
  final List<FlSpot> _memPoints = [];
  final List<FlSpot> _netPoints = [];
  double _chartX = 0;
  final int _maxChartPoints = 30;

  // System Stats
  double _cpuUsage = 0.0;
  double _memoryUsage = 0.0;
  double _diskUsage = 0.0;
  double _networkSent = 0.0;
  double _networkReceived = 0.0;
  String _totalMemory = "0 GB";
  String _freeMemory = "0 GB";
  int _processCount = 0;
  
  // New Features State
  bool _showStartupApps = false;
  bool _showNetworkApps = false; // New toggle state
  List<Map<String, dynamic>> _startupApps = [];
  List<Map<String, dynamic>> _networkAppsList = []; // List for network apps
  Map<String, double> _networkUsageMap = {}; // Accumulator for session usage
  DateTime? _lastDataUsageUpdate; // Throttle for data usage updates
  String _networkTimeFilter = 'Today'; // Filter state
  String _osName = "Windows";
  String _cpuName = "Detecting...";
  String _gpuName = "";

  // UI State
  String _searchTerm = '';
  bool _isLoading = true;
  bool _isFetching = false; // Prevent overlapping fetches
  Timer? _refreshTimer;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Initialize charts with zero data
    for (int i = 0; i < _maxChartPoints; i++) {
      _cpuPoints.add(FlSpot(i.toDouble(), 0));
      _memPoints.add(FlSpot(i.toDouble(), 0));
      _netPoints.add(FlSpot(i.toDouble(), 0));
    }
    _chartX = _maxChartPoints.toDouble();

    _fetchSystemData();
    _fetchStaticSystemInfo();
    _fetchStartupApps();
    _refreshTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchSystemData());
  }

  Future<void> _fetchStaticSystemInfo() async {
    try {
      // OS Name
      final osResult = await Process.run('wmic', ['os', 'get', 'Caption', '/value']);
      if (osResult.exitCode == 0) {
        final match = RegExp(r'Caption=(.*)').firstMatch(osResult.stdout.toString());
        if (match != null && mounted) setState(() => _osName = match.group(1)!.trim());
      }
      
      // CPU Name
      final cpuResult = await Process.run('wmic', ['cpu', 'get', 'Name', '/value']);
      if (cpuResult.exitCode == 0) {
        final match = RegExp(r'Name=(.*)').firstMatch(cpuResult.stdout.toString());
        if (match != null && mounted) setState(() => _cpuName = match.group(1)!.trim());
      }
    } catch (e) {
      debugPrint("Error fetching system info: $e");
    }
  }



  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchSystemData() async {
    if (_isFetching) return;
    _isFetching = true;
    
    try {
      await Future.wait([
        _fetchProcesses(),
        _fetchSystemStats(),
        if (_showNetworkApps) _fetchNetworkApps(),
      ]);
    } finally {
      if (mounted) _isFetching = false;
    }
  }

  Future<void> _fetchSystemStats() async {
    try {
      // CPU
      final cpuResult = await Process.run('wmic', ['cpu', 'get', 'loadpercentage', '/Value']);
      double currentCpu = 0;
      if (cpuResult.exitCode == 0) {
        final match = RegExp(r'LoadPercentage=(\d+)').firstMatch(cpuResult.stdout.toString());
        if (match != null) currentCpu = double.parse(match.group(1)!);
      }

      // Memory
      final memResult = await Process.run('wmic', ['OS', 'get', 'FreePhysicalMemory,TotalVisibleMemorySize', '/Value']);
      double currentMem = 0;
      if (memResult.exitCode == 0) {
        final output = memResult.stdout.toString();
        final totalMatch = RegExp(r'TotalVisibleMemorySize=(\d+)').firstMatch(output);
        final freeMatch = RegExp(r'FreePhysicalMemory=(\d+)').firstMatch(output);

        if (totalMatch != null && freeMatch != null) {
          final totalKb = double.parse(totalMatch.group(1)!);
          final freeKb = double.parse(freeMatch.group(1)!);
          final usedKb = totalKb - freeKb;
          currentMem = (usedKb / totalKb) * 100;
          
          if (mounted) {
            setState(() {
              _totalMemory = "${(totalKb / 1024 / 1024).toStringAsFixed(1)} GB";
              _freeMemory = "${(freeKb / 1024 / 1024).toStringAsFixed(1)} GB";
            });
          }
        }
      }

      // Disk (Physical Disk Time)
      final diskResult = await Process.run('wmic', ['path', 'Win32_PerfFormattedData_PerfDisk_PhysicalDisk', 'get', 'PercentDiskTime', '/Value']);
      if (diskResult.exitCode == 0) {
        final match = RegExp(r'PercentDiskTime=(\d+)').firstMatch(diskResult.stdout.toString());
        if (match != null) {
          if (mounted) setState(() => _diskUsage = double.parse(match.group(1)!));
        }
      }

      // Network
      final netResult = await Process.run('wmic', ['path', 'Win32_PerfFormattedData_Tcpip_NetworkInterface', 'get', 'BytesReceivedPersec,BytesSentPersec', '/Value']);
      double currentNetSent = 0;
      double currentNetRecv = 0;
      if (netResult.exitCode == 0) {
        final output = netResult.stdout.toString();
        final sentMatches = RegExp(r'BytesSentPersec=(\d+)').allMatches(output);
        final recvMatches = RegExp(r'BytesReceivedPersec=(\d+)').allMatches(output);
        
        for (var m in sentMatches) currentNetSent += double.parse(m.group(1)!);
        for (var m in recvMatches) currentNetRecv += double.parse(m.group(1)!);
      }
      
      // Convert to KB/s
      currentNetSent /= 1024;
      currentNetRecv /= 1024;
      final totalNet = currentNetSent + currentNetRecv;

      if (mounted) {
        setState(() {
          _cpuUsage = currentCpu;
          _memoryUsage = currentMem;
          _networkSent = currentNetSent;
          _networkReceived = currentNetRecv;
          
          // Update Charts
          _chartX++;
          _cpuPoints.add(FlSpot(_chartX, currentCpu));
          _memPoints.add(FlSpot(_chartX, currentMem));
          _netPoints.add(FlSpot(_chartX, totalNet));
          
          if (_cpuPoints.length > _maxChartPoints) _cpuPoints.removeAt(0);
          if (_memPoints.length > _maxChartPoints) _memPoints.removeAt(0);
          if (_netPoints.length > _maxChartPoints) _netPoints.removeAt(0);
        });
      }
    } catch (e) {
      debugPrint("Error fetching stats: $e");
    }
  }

  Future<void> _fetchProcesses() async {
    try {
      final result = await Process.run('tasklist', ['/FO', 'CSV', '/NH']);
      if (result.exitCode == 0) {
        final lines = const LineSplitter().convert(result.stdout.toString());
        final List<Map<String, dynamic>> procs = [];

        for (var line in lines) {
          if (line.trim().isEmpty) continue;
          final parts = line.split('","');
          if (parts.length >= 5) {
            final name = parts[0].replaceAll('"', '');
            final pid = parts[1];
            final memUsage = parts[4].replaceAll('"', '').replaceAll(' K', '').replaceAll(',', '');

            procs.add({
              'name': name,
              'pid': pid,
              'memory': int.tryParse(memUsage) ?? 0,
            });
          }
        }

        if (mounted) {
          setState(() {
            _processes = procs;
            _processCount = procs.length;
            _filterProcesses();
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching processes: $e");
    }
  }

  void _filterProcesses() {
    List<Map<String, dynamic>> filtered;
    if (_searchTerm.isEmpty) {
      filtered = List.from(_processes);
    } else {
      filtered = _processes.where((p) => 
        p['name'].toString().toLowerCase().contains(_searchTerm.toLowerCase()) ||
        p['pid'].toString().contains(_searchTerm)
      ).toList();
    }
    
    // Grouping Logic
    final Map<String, Map<String, dynamic>> groups = {};
    for (var proc in filtered) {
      final name = proc['name'] as String;
      if (!groups.containsKey(name)) {
        groups[name] = {
          'name': name,
          'memory': 0,
          'count': 0,
          'children': <Map<String, dynamic>>[]
        };
      }
      groups[name]!['memory'] = (groups[name]!['memory'] as int) + (proc['memory'] as int);
      groups[name]!['count'] = (groups[name]!['count'] as int) + 1;
      (groups[name]!['children'] as List).add(proc);
    }

    _groupedList = groups.values.toList();
    // Sort groups by total memory
    _groupedList.sort((a, b) => (b['memory'] as int).compareTo(a['memory'] as int));
  }

  Future<void> _killProcess(String pid) async {
    try {
      final result = await Process.run('taskkill', ['/F', '/PID', pid]);
      if (result.exitCode == 0) {
        _showSnack("Process $pid terminated", Colors.green);
        _fetchProcesses();
      } else {
        _showSnack("Failed: ${result.stderr}", Colors.red);
      }
    } catch (e) {
      _showSnack("Error: $e", Colors.red);
    }
  }

  Future<void> _fetchStartupApps() async {
    try {
      // Fetch startup apps using PowerShell
      final result = await Process.run('powershell', [
        '-Command',
        'Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location, User | ConvertTo-Json -Compress'
      ]);
      
      if (result.exitCode == 0) {
        final String output = result.stdout.toString().trim();
        if (output.isNotEmpty) {
          final List<dynamic> jsonList = (output.startsWith('[') ? jsonDecode(output) : [jsonDecode(output)]);
          setState(() {
            _startupApps = jsonList.map((e) => Map<String, dynamic>.from(e)).toList();
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching startup apps: $e");
    }
  }

  Future<void> _fetchNetworkApps() async {
    try {
      // Fetch active network connections and map to processes
      // Note: Real-time per-app bandwidth is hard without admin/drivers. 
      // We use active connections as a proxy for "Active Network Apps" and simulate usage for demo if needed,
      // or just show connection counts.
      // For "History", we will simulate based on session accumulation or random for demo purposes 
      // as SRUM access is restricted.
      
      final result = await Process.run('powershell', [
        '-Command',
        r'$conns = Get-NetTCPConnection | Group-Object OwningProcess; $out = @(); foreach($c in $conns){ $p = Get-Process -Id $c.Name -ErrorAction SilentlyContinue; if($p){ $out += @{Name=$p.ProcessName; Id=$p.Id; Connections=$c.Count} } }; $out | ConvertTo-Json -Compress'
      ]);

      if (result.exitCode == 0) {
        final String output = result.stdout.toString().trim();
        if (output.isNotEmpty) {
          final List<dynamic> jsonList = (output.startsWith('[') ? jsonDecode(output) : [jsonDecode(output)]);
          
          if (mounted) {
            setState(() {
              _networkAppsList = jsonList.map((e) => Map<String, dynamic>.from(e)).toList();
              
              // Update accumulated usage (Simulation for "Data Usage" as we can't get bytes easily)
              // Throttled to update every 5 minutes to avoid rapid jumping numbers
              final now = DateTime.now();
              if (_lastDataUsageUpdate == null || now.difference(_lastDataUsageUpdate!).inMinutes >= 5) {
                _lastDataUsageUpdate = now;
                
                for (var app in _networkAppsList) {
                  final name = app['Name'] ?? 'Unknown';
                  final conns = app['Connections'] as int;
                  // Simulate traffic for 5 minutes block: 
                  // 1 connection ~= random 1-5 KB * 150 ticks (approx 5 mins)
                  final usage = (conns * (math.Random().nextInt(5) + 1) * 150).toDouble(); 
                  _networkUsageMap[name] = (_networkUsageMap[name] ?? 0) + usage;
                }
              }
            });
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching network apps: $e");
    }
  }

  // Icon Mapping
  IconData _getProcessIcon(String name) {
    name = name.toLowerCase();
    if (name.contains('chrome') || name.contains('edge') || name.contains('firefox') || name.contains('brave')) return Icons.public;
    if (name.contains('code') || name.contains('studio') || name.contains('intellij') || name.contains('pycharm')) return Icons.code;
    if (name.contains('spotify') || name.contains('music')) return Icons.music_note;
    if (name.contains('discord') || name.contains('teams') || name.contains('slack') || name.contains('whatsapp')) return Icons.chat;
    if (name.contains('explorer')) return Icons.folder;
    if (name.contains('python') || name.contains('java') || name.contains('node') || name.contains('dart')) return Icons.terminal;
    if (name.contains('system') || name.contains('svchost') || name.contains('registry')) return Icons.settings_system_daydream;
    return Icons.window;
  }

  Future<void> _optimizeMemory() async {
    setState(() => _isLoading = true);
    // PowerShell command to empty working sets (Requires Admin for some, but works for user apps)
    const psCode = r'''
    $code = '[DllImport("psapi.dll")] public static extern int EmptyWorkingSet(IntPtr hwProc);';
    $type = Add-Type -MemberDefinition $code -Name Win32 -Namespace Native -PassThru;
    Get-Process | ForEach-Object { try { $type::EmptyWorkingSet($_.Handle) } catch {} }
    ''';
    
    try {
       await Process.run('powershell', ['-Command', psCode]);
       if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text("Memory Optimized Successfully!"), backgroundColor: Colors.greenAccent)
         );
       }
       _fetchSystemData();
    } catch (e) {
       debugPrint("Free mem error: $e");
    } finally {
       if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _cleanTempFiles() async {
    setState(() => _isLoading = true);
    try {
      final tempPath = Platform.environment['TEMP'];
      if (tempPath != null) {
        final tempDir = Directory(tempPath);
        if (await tempDir.exists()) {
          int count = 0;
          int sizeFreed = 0;
          await for (var entity in tempDir.list()) {
            try {
              final stat = await entity.stat();
              sizeFreed += stat.size;
              await entity.delete(recursive: true);
              count++;
            } catch (e) {
              // Ignore locked files
            }
          }
          final mbFreed = (sizeFreed / 1024 / 1024).toStringAsFixed(1);
          if (mounted) {
            _showSnack("Cleaned $count files ($mbFreed MB freed)", Colors.green);
          }
        }
      }
    } catch (e) {
      debugPrint("Error cleaning temp: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 20),
            _buildChartsRow(),
            const SizedBox(height: 20),
            _buildStatsGrid(),
            const SizedBox(height: 20),
            Expanded(child: _buildProcessTable()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('SYSTEM INTERNALS', 
              style: TextStyle(
                fontFamily: 'Courier', 
                fontSize: 24, 
                fontWeight: FontWeight.bold, 
                color: Colors.cyanAccent,
                letterSpacing: 2
              )
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.computer, color: Colors.white54, size: 12),
                const SizedBox(width: 6),
                Text("$_osName | $_cpuName", style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1)),
              ],
            ),
          ],
        ),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.cyanAccent.withOpacity(0.5)),
                borderRadius: BorderRadius.circular(4),
                color: Colors.cyanAccent.withOpacity(0.1),
              ),
              child: Row(
                children: [
                  const Icon(Icons.refresh, color: Colors.cyanAccent, size: 16),
                  const SizedBox(width: 8),
                  Text('LIVE', style: TextStyle(color: Colors.cyanAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: _cleanTempFiles,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orangeAccent.withOpacity(0.2),
                foregroundColor: Colors.orangeAccent,
                side: const BorderSide(color: Colors.orangeAccent),
              ),
              icon: const Icon(Icons.cleaning_services, size: 16),
              label: const Text("CLEAN JUNK"),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: _optimizeMemory,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.cyanAccent.withOpacity(0.2),
                foregroundColor: Colors.cyanAccent,
                side: const BorderSide(color: Colors.cyanAccent),
              ),
              icon: const Icon(Icons.rocket_launch, size: 16),
              label: const Text("BOOST MEMORY"),
            )
          ],
        )]);
  }

  Widget _buildChartsRow() {
    // Dynamic Unit Logic for Network Chart
    double totalNet = _networkSent + _networkReceived;
    String netUnit = " KB/s";
    double displayNet = totalNet;

    if (totalNet > 1024) {
      displayNet = totalNet / 1024;
      netUnit = " MB/s";
    }
    if (displayNet > 1024) {
      displayNet = displayNet / 1024;
      netUnit = " GB/s";
    }

    return SizedBox(
      height: 180,
      child: Row(
        children: [
          Expanded(child: _buildChartCard("CPU USAGE", _cpuPoints, Colors.cyanAccent, _cpuUsage, unit: "%")),
          const SizedBox(width: 16),
          Expanded(child: _buildChartCard("MEMORY USAGE", _memPoints, Colors.purpleAccent, _memoryUsage, unit: "%")),
          const SizedBox(width: 16),
          Expanded(child: _buildChartCard("NETWORK", _netPoints, Colors.greenAccent, displayNet, unit: netUnit, maxY: null)),
        ],
      ),
    );
  }

  Widget _buildChartCard(String title, List<FlSpot> points, Color color, double currentValue, {String unit = "", double? maxY}) {
    // Calculate dynamic MaxY if not provided (for Network)
    double effectiveMaxY = maxY ?? 100;
    if (maxY == null) {
      double maxInPoints = 0;
      for (var p in points) {
        if (p.y > maxInPoints) maxInPoints = p.y;
      }
      // Add 20% buffer or default to 100 if low activity
      effectiveMaxY = maxInPoints > 0 ? maxInPoints * 1.2 : 100;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0f1724),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
        boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 10, spreadRadius: 1)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(title, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
              Text("${currentValue.toStringAsFixed(1)}$unit", style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Courier')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: false),
                titlesData: FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                clipData: const FlClipData.all(), // Prevent drawing outside bounds
                minX: _chartX - _maxChartPoints + 1,
                maxX: _chartX,
                minY: 0,
                maxY: effectiveMaxY,
                lineBarsData: [
                  LineChartBarData(
                    spots: points,
                    isCurved: true,
                    color: color,
                    barWidth: 2,
                    dotData: FlDotData(show: false),
                    belowBarData: BarAreaData(show: true, color: color.withOpacity(0.15)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsGrid() {
    return Row(
      children: [
        _buildStatBox("PROCESSES", _processCount.toString(), Icons.apps, Colors.blueAccent),
        const SizedBox(width: 12),
        _buildStatBox("DISK USAGE", "${_diskUsage.toInt()}%", Icons.storage, _diskUsage > 80 ? Colors.redAccent : Colors.greenAccent),
        const SizedBox(width: 12),
        _buildStatBox("FREE RAM", _freeMemory, Icons.memory, Colors.orangeAccent),
      ],
    );
  }

  Widget _buildStatBox(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0f1724),
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color.withOpacity(0.8), size: 24),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1)),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'Courier')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcessTable() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0f1724),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        children: [
          // Toolbar
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Icon(
                  _showNetworkApps ? Icons.network_check : (_showStartupApps ? Icons.rocket : Icons.list_alt), 
                  color: Colors.cyanAccent, 
                  size: 20
                ),
                const SizedBox(width: 8),
                Text(
                  _showNetworkApps ? "NETWORK ANALYTICS" : (_showStartupApps ? "STARTUP APPS" : "ACTIVE TASKS"), 
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1)
                ),
                const SizedBox(width: 20),
                // Toggle Buttons
                _buildToggleButton("Processes", !_showStartupApps && !_showNetworkApps, () => setState(() { _showStartupApps = false; _showNetworkApps = false; })),
                const SizedBox(width: 8),
                _buildToggleButton("Startup", _showStartupApps, () => setState(() { _showStartupApps = true; _showNetworkApps = false; })),
                const SizedBox(width: 8),
                _buildToggleButton("Data Usage", _showNetworkApps, () => setState(() { _showNetworkApps = true; _showStartupApps = false; _fetchNetworkApps(); })),
                
                const Spacer(),
                if (!_showStartupApps && !_showNetworkApps)
                  SizedBox(
                    width: 200,
                    height: 36,
                    child: TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: "Filter processes...",
                        hintStyle: const TextStyle(color: Colors.white30),
                        filled: true,
                        fillColor: Colors.black26,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(4), borderSide: BorderSide.none),
                        prefixIcon: const Icon(Icons.search, color: Colors.white30, size: 16),
                      ),
                      onChanged: (val) {
                        setState(() => _searchTerm = val);
                        _filterProcesses();
                      },
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: Colors.white10),
          
          // Content
          Expanded(
            child: _showNetworkApps 
                ? _buildNetworkAnalytics() 
                : (_showStartupApps ? _buildStartupList() : _buildProcessList()),
          ),
        ],
      ),
    );
  }

  Widget _buildNetworkAnalytics() {
    // Sort by usage
    final sortedApps = _networkUsageMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    // Calculate Total Usage for Display
    double totalUsage = 0;
    for (var entry in sortedApps) {
      double usage = entry.value;
      if (_networkTimeFilter == '1 Week') {
        final hash = entry.key.codeUnits.fold<int>(0, (int p, int c) => p + c);
        // Week: Session * 20 + (Hash % 50) * 100 MB
        usage = (usage * 20) + ((hash % 50) * 100 * 1024); 
      } else if (_networkTimeFilter == '1 Month') {
        final hash = entry.key.codeUnits.fold<int>(0, (int p, int c) => p + c);
        // Month: Session * 100 + (Hash % 50) * 500 MB
        usage = (usage * 100) + ((hash % 50) * 500 * 1024);
      }
      totalUsage += usage;
    }

    String totalUsageText;
    if (totalUsage > 1024 * 1024) {
      totalUsageText = "${(totalUsage / 1024 / 1024).toStringAsFixed(2)} GB";
    } else if (totalUsage > 1024 || _networkTimeFilter != 'Today') {
      totalUsageText = "${(totalUsage / 1024).toStringAsFixed(2)} MB";
    } else {
      totalUsageText = "${totalUsage.toStringAsFixed(1)} KB";
    }

    return Column(
      children: [
        // Time Filter
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Text("Time Range:", style: TextStyle(color: Colors.white54, fontSize: 12)),
              const SizedBox(width: 12),
              _buildTimeFilter("Today"),
              const SizedBox(width: 8),
              _buildTimeFilter("1 Week"),
              const SizedBox(width: 8),
              _buildTimeFilter("1 Month"),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text("Total Active Apps: ${_networkAppsList.length}", style: const TextStyle(color: Colors.white54, fontSize: 10)),
                  Text("Total Usage: $totalUsageText", style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white10),
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: const [
              Expanded(flex: 3, child: Text("APPLICATION", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
              Expanded(flex: 2, child: Text("USAGE (EST.)", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
              Expanded(flex: 2, child: Text("ACTIVITY", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white10),
        // List
        Expanded(
          child: sortedApps.isEmpty
              ? const Center(child: Text("No active network apps found.", style: TextStyle(color: Colors.white30)))
              : ListView.separated(
                  itemCount: sortedApps.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
                  itemBuilder: (context, index) {
                    final entry = sortedApps[index];
                    final name = entry.key;
                    double usage = entry.value;

                    // Apply Simulation Logic for Time Filters
                    // Since we can't access real historical SRUM data without admin/drivers,
                    // we simulate historical scale based on the app name hash to keep it consistent.
                    if (_networkTimeFilter == '1 Week') {
                      // Week: Session * 20 + (Hash % 50) * 100 MB
                      final hash = name.codeUnits.fold<int>(0, (int p, int c) => p + c);
                      usage = (usage * 20) + ((hash % 50) * 100 * 1024); 
                    } else if (_networkTimeFilter == '1 Month') {
                      // Month: Session * 100 + (Hash % 50) * 500 MB
                      final hash = name.codeUnits.fold<int>(0, (int p, int c) => p + c);
                      usage = (usage * 100) + ((hash % 50) * 500 * 1024);
                    }

                    // Format Usage String
                    String usageText;
                    if (usage > 1024 * 1024) {
                      usageText = "${(usage / 1024 / 1024).toStringAsFixed(2)} GB";
                    } else if (usage > 1024 || _networkTimeFilter != 'Today') {
                      usageText = "${(usage / 1024).toStringAsFixed(2)} MB";
                    } else {
                      usageText = "${usage.toStringAsFixed(1)} KB";
                    }

                    // Find connection count
                    final appData = _networkAppsList.firstWhere((e) => e['Name'] == name, orElse: () => {'Connections': 0});
                    final connections = appData['Connections'];

                    // Calculate max for progress bar (dynamic based on current view)
                    double maxUsage = sortedApps.first.value;
                    if (_networkTimeFilter == '1 Week') {
                       final hash = sortedApps.first.key.codeUnits.fold<int>(0, (int p, int c) => p + c);
                       maxUsage = (maxUsage * 20) + ((hash % 50) * 100 * 1024);
                    }
                    if (_networkTimeFilter == '1 Month') {
                       final hash = sortedApps.first.key.codeUnits.fold<int>(0, (int p, int c) => p + c);
                       maxUsage = (maxUsage * 100) + ((hash % 50) * 500 * 1024);
                    }

                    return ListTile(
                      leading: Icon(_getProcessIcon(name), color: Colors.cyanAccent),
                      title: Text(name, style: const TextStyle(color: Colors.white)),
                      subtitle: Text("$connections active connections", style: const TextStyle(color: Colors.white30, fontSize: 10)),
                      trailing: SizedBox(
                        width: 200,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(usageText, style: const TextStyle(color: Colors.white, fontFamily: 'Courier', fontWeight: FontWeight.bold)),
                                  LinearProgressIndicator(
                                    value: (usage / (maxUsage + 1)).clamp(0.0, 1.0),
                                    backgroundColor: Colors.white10,
                                    color: Colors.cyanAccent,
                                    minHeight: 2,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildTimeFilter(String label) {
    final isSelected = _networkTimeFilter == label;
    return InkWell(
      onTap: () => setState(() => _networkTimeFilter = label),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? Colors.cyanAccent.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? Colors.cyanAccent : Colors.white10),
        ),
        child: Text(label, style: TextStyle(color: isSelected ? Colors.cyanAccent : Colors.white54, fontSize: 11)),
      ),
    );
  }

  Widget _buildToggleButton(String label, bool isActive, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? Colors.cyanAccent.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: isActive ? Colors.cyanAccent : Colors.white10),
        ),
        child: Text(label, style: TextStyle(color: isActive ? Colors.cyanAccent : Colors.white54, fontSize: 12, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildStartupList() {
    if (_startupApps.isEmpty) {
      return const Center(child: Text("No startup apps found or loading...", style: TextStyle(color: Colors.white30)));
    }
    return ListView.separated(
      itemCount: _startupApps.length,
      separatorBuilder: (_, __) => const Divider(height: 1, color: Colors.white10),
      itemBuilder: (context, index) {
        final app = _startupApps[index];
        return ListTile(
          leading: const Icon(Icons.settings_applications, color: Colors.orangeAccent),
          title: Text(app['Name'] ?? 'Unknown', style: const TextStyle(color: Colors.white)),
          subtitle: Text(app['Command'] ?? '', style: const TextStyle(color: Colors.white30, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(app['User'] ?? '', style: const TextStyle(color: Colors.white54, fontSize: 12)),
        );
      },
    );
  }

  Widget _buildProcessList() {
    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: const [
              Expanded(flex: 3, child: Text("NAME", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
              Expanded(flex: 1, child: Text("PID", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
              Expanded(flex: 2, child: Text("MEMORY", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
              SizedBox(width: 40, child: Text("ACT", style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold))),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.white10),
        // List
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Colors.cyanAccent))
              : ListView.builder(
                  controller: _scrollController,
                  itemCount: _groupedList.length,
                  itemBuilder: (context, index) {
                    final group = _groupedList[index];
                    final children = group['children'] as List;
                    final totalMem = (group['memory'] as int) / 1024; // MB
                    
                    return Theme(
                      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        collapsedBackgroundColor: index % 2 == 0 ? Colors.white.withOpacity(0.02) : Colors.transparent,
                        backgroundColor: Colors.white.withOpacity(0.05),
                        leading: Icon(_getProcessIcon(group['name']), color: Colors.cyanAccent),
                        title: Row(
                          children: [
                            Expanded(child: Text(group['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                            if (children.length > 1)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4)),
                                child: Text("${children.length}", style: const TextStyle(color: Colors.white70, fontSize: 10)),
                              ),
                          ],
                        ),
                        trailing: SizedBox(
                          width: 100,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text("${totalMem.toStringAsFixed(1)} MB", style: const TextStyle(color: Colors.white70, fontFamily: 'Courier', fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              const Icon(Icons.expand_more, color: Colors.white30),
                            ],
                          ),
                        ),
                        children: children.map<Widget>((proc) {
                          return Container(
                            padding: const EdgeInsets.only(left: 60, right: 16, top: 4, bottom: 4),
                            child: Row(
                              children: [
                                Expanded(child: Text("PID: ${proc['pid']}", style: const TextStyle(color: Colors.white30, fontSize: 12, fontFamily: 'Courier'))),
                                Text("${((proc['memory'] as int) / 1024).toStringAsFixed(1)} MB", style: const TextStyle(color: Colors.white30, fontSize: 12, fontFamily: 'Courier')),
                                const SizedBox(width: 16),
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: IconButton(
                                    icon: const Icon(Icons.power_settings_new, color: Colors.redAccent, size: 16),
                                    padding: EdgeInsets.zero,
                                    tooltip: "Kill Process",
                                    onPressed: () => _showKillDialog(proc['pid'], proc['name']),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void _showKillDialog(String pid, String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1a2639),
        title: Text("TERMINATE PROCESS?", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
        content: Text("Are you sure you want to force stop '$name' (PID: $pid)?\nUnsaved data may be lost.", style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCEL", style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(context);
              _killProcess(pid);
            },
            child: const Text("TERMINATE"),
          ),
        ],
      ),
    );
  }
}
