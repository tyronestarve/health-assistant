import 'package:flutter/material.dart';
import 'package:health_assistant_app/services/sheets_service.dart';
import 'package:health_assistant_app/models/health_record.dart';
import 'package:intl/intl.dart';

class InjectionScreen extends StatefulWidget {
  const InjectionScreen({super.key});

  @override
  State<InjectionScreen> createState() => _InjectionScreenState();
}

class _InjectionScreenState extends State<InjectionScreen> {
  final SheetsService _sheets = SheetsService();
  bool _isLoading = false;
  List<HealthRecord> _injections = [];

  // Site Constants (Chinese)
  final List<String> _sites = ["左大腿", "右大腿", "右脐周", "左脐周"];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final records = await _sheets.fetchLocalRecords();
      final injections = records.where((r) => r.hasInjection).toList();
      // Sort Date DESC for list, but we might need latest for logic
      injections.sort((a, b) => b.date.compareTo(a.date));
      setState(() => _injections = injections);
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Rotation Logic: Left Thigh -> Right Thigh -> Right Abdomen -> Left Abdomen -> Loop
  String _recommendNextSite() {
    if (_injections.isEmpty) return _sites[0];
    
    // Get latest injection (first in list since sorted DESC)
    final last = _injections.first;
    final lastSite = _mapSiteToChinese(last.injectionSite); 
    
    int index = _sites.indexOf(lastSite);
    if (index == -1) return _sites[0]; // Default if unknown
    
    // Next in sequence
    return _sites[(index + 1) % _sites.length];
  }

  String _mapSiteToChinese(String site) {
    if (site.contains("Left Thigh")) return "左大腿";
    if (site.contains("Right Thigh")) return "右大腿";
    if (site.contains("Left Abdomen")) return "左脐周";
    if (site.contains("Right Abdomen")) return "右脐周";
    return site; // Already Chinese or unknown
  }

  Future<void> _showAddDialog() async {
    DateTime date = DateTime.now();
    String dose = "2.5mg";
    String recommendedSite = _recommendNextSite();
    String site = recommendedSite;
    
    final doses = ["2.5mg", "5.0mg", "7.5mg", "10.0mg", "12.5mg", "15.0mg"];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("记录注射 (Log Injection)"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      const Icon(Icons.lightbulb, color: Colors.green, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text("推荐部位: $recommendedSite (轮替)", style: TextStyle(color: Colors.green.shade900, fontSize: 13))),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(DateFormat('yyyy-MM-dd').format(date)),
                  leading: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final d = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now());
                    if (d != null) setStateDialog(() => date = d);
                  },
                ),
                DropdownButtonFormField<String>(
                  value: dose,
                  decoration: const InputDecoration(labelText: "剂量 (Dosage)", icon: Icon(Icons.vaccines)),
                  items: doses.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                  onChanged: (v) => setStateDialog(() => dose = v!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: site,
                  decoration: const InputDecoration(labelText: "部位 (Site)", icon: Icon(Icons.location_on)),
                  items: _sites.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) => setStateDialog(() => site = v!),
                ),
              ],
            ),
            actions: [
              TextButton(child: const Text("取消"), onPressed: () => Navigator.pop(ctx)),
              FilledButton(
                child: const Text("保存"),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _saveInjection(date, dose, site);
                },
              )
            ],
          );
        }
      ),
    );
  }

  Future<void> _saveInjection(DateTime date, String dose, String site) async {
    setState(() => _isLoading = true);
    try {
      final success = await _sheets.addInjection(date, dose, site: site);
      if (success) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("已保存!")));
        _loadData();
      } else {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("保存失败"), backgroundColor: Colors.red));
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Debug Backfill for 1.10 and 1.17 (Corrected for new Chinese Names)
  Future<void> _runBackfill() async {
    setState(() => _isLoading = true);
    try {
      // 1.10 -> Left Thigh (左大腿)
      await _sheets.addInjection(DateTime(2026, 1, 10), "2.5mg", site: "左大腿");
      // 1.17 -> Right Abdomen (右脐周)
      await _sheets.addInjection(DateTime(2026, 1, 17), "2.5mg", site: "右脐周");
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("历史数据已回填!")));
      _loadData();
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("注射记录"),
        actions: [
          IconButton(
            icon: const Icon(Icons.build_circle_outlined),
            tooltip: "Backfill Old Data",
            onPressed: _runBackfill, 
          )
        ],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _injections.length,
            itemBuilder: (ctx, i) {
              final item = _injections[i];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.indigo.shade100,
                    child: const Text("💉"),
                  ),
                  title: Text("${DateFormat('yyyy-MM-dd').format(item.date)}"),
                  subtitle: Text("部位: ${_mapSiteToChinese(item.injectionSite.isEmpty ? 'Unknown' : item.injectionSite)}"),
                  trailing: Text(item.injectionDose, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.indigo)),
                ),
              );
            },
          ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddDialog,
        icon: const Icon(Icons.add),
        label: const Text("添加记录"),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
    );
  }
}
