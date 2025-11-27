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
  double _chartX = 0;
  final int _maxChartPoints = 30;

  // System Stats
  double _cpuUsage = 0.0;
  double _memoryUsage = 0.0;
  double _diskUsage = 0.0;
  String _totalMemory = "0 GB";
  String _freeMemory = "0 GB";
  int _processCount = 0;
  
  // New Features State
  bool _showStartupApps = false;
  List<Map<String, dynamic>> _startupApps = [];
  String _osName = "Windows";
  String _cpuName = "Detecting...";
  String _gpuName = "";

  // UI State
  String _searchTerm = '';
  bool _isLoading = true;
  Timer? _refreshTimer;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Initialize charts with zero data
    for (int i = 0; i < _maxChartPoints; i++) {
      _cpuPoints.add(FlSpot(i.toDouble(), 0));
      _memPoints.add(FlSpot(i.toDouble(), 0));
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
        if (match != null) setState(() => _osName = match.group(1)!.trim());
      }
      
      // CPU Name
      final cpuResult = await Process.run('wmic', ['cpu', 'get', 'Name', '/value']);
      if (cpuResult.exitCode == 0) {
        final match = RegExp(r'Name=(.*)').firstMatch(cpuResult.stdout.toString());
        if (match != null) setState(() => _cpuName = match.group(1)!.trim());
      }
    } catch (e) {
      debugPrint("Error fetching system info: $e");
    }
  }

  Future<void> _fetchStartupApps() async {
    try {
      // Using PowerShell to get startup apps
      const psCode = "Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location, User | ConvertTo-Json";
      final result = await Process.run('powershell', ['-Command', psCode]);
      
      if (result.exitCode == 0) {
        final output = result.stdout.toString().trim();
        if (output.isNotEmpty) {
          final List<dynamic> json = jsonDecode(output) is List ? jsonDecode(output) : [jsonDecode(output)];
          setState(() {
            _startupApps = json.map((e) => {
              'name': e['Name'] ?? 'Unknown',
              'command': e['Command'] ?? '',
              'location': e['Location'] ?? '',
              'user': e['User'] ?? ''
            }).toList();
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching startup apps: $e");
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _fetchSystemData() async {
    await Future.wait([
      _fetchProcesses(),
      _fetchSystemStats(),
    ]);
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

      if (mounted) {
        setState(() {
          _cpuUsage = currentCpu;
          _memoryUsage = currentMem;
          
          // Update Charts
          _chartX++;
          _cpuPoints.add(FlSpot(_chartX, currentCpu));
          _memPoints.add(FlSpot(_chartX, currentMem));
          
          if (_cpuPoints.length > _maxChartPoints) _cpuPoints.removeAt(0);
          if (_memPoints.length > _maxChartPoints) _memPoints.removeAt(0);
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
    return SizedBox(
      height: 180,
      child: Row(
        children: [
          Expanded(child: _buildChartCard("CPU USAGE", _cpuPoints, Colors.cyanAccent, _cpuUsage)),
          const SizedBox(width: 16),
          Expanded(child: _buildChartCard("MEMORY USAGE", _memPoints, Colors.purpleAccent, _memoryUsage)),
        ],
      ),
    );
  }

  Widget _buildChartCard(String title, List<FlSpot> points, Color color, double currentValue) {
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
              Text("${currentValue.toStringAsFixed(1)}%", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Courier')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: false),
                titlesData: FlTitlesData(show: false),
                borderData: FlBorderData(show: false),
                minX: _chartX - _maxChartPoints + 1,
                maxX: _chartX,
                minY: 0,
                maxY: 100,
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
                Icon(_showStartupApps ? Icons.rocket : Icons.list_alt, color: Colors.cyanAccent, size: 20),
                const SizedBox(width: 8),
                Text(_showStartupApps ? "STARTUP APPS" : "ACTIVE TASKS", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1)),
                const SizedBox(width: 20),
                // Toggle Buttons
                _buildToggleButton("Processes", !_showStartupApps, () => setState(() => _showStartupApps = false)),
                const SizedBox(width: 8),
                _buildToggleButton("Startup", _showStartupApps, () => setState(() => _showStartupApps = true)),
                
                const Spacer(),
                if (!_showStartupApps)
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
            child: _showStartupApps ? _buildStartupList() : _buildProcessList(),
          ),
        ],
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
          title: Text(app['name'], style: const TextStyle(color: Colors.white)),
          subtitle: Text(app['command'], style: const TextStyle(color: Colors.white30, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Text(app['user'], style: const TextStyle(color: Colors.white54, fontSize: 12)),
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
