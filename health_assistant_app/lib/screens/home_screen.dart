import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:health_assistant_app/services/sheets_service.dart';
import 'package:health_assistant_app/services/gemini_service.dart';
import 'package:health_assistant_app/services/storage_service.dart';
import 'package:health_assistant_app/models/health_record.dart';
import 'dart:convert';
import 'package:intl/intl.dart';

enum ViewMode { daily, weekly, monthly }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final SheetsService _sheets = SheetsService();
  final GeminiService _gemini = GeminiService();
  final StorageService _storage = StorageService();
  final ImagePicker _picker = ImagePicker();

  bool _isInit = false;
  bool _isLoading = false;
  String _status = "Connecting to Sheets...";
  List<HealthRecord> _records = [];
  ViewMode _viewMode = ViewMode.daily; // Default View

  @override
  void initState() {
    super.initState();
    _loadLocalData();
  }

  Future<void> _loadLocalData() async {
    try {
      setState(() => _status = "Loading local data...");
      
      final records = await _sheets.fetchLocalRecords();
      records.sort((a, b) => b.date.compareTo(a.date));

      setState(() {
        _isInit = true;
        _records = records;
        _status = records.isNotEmpty ? "Ready (${records.length} items)" : "No local data";
      });
      print('✅ Local data loaded: ${records.length}');
      
      _initSheetsInBackground();
      
    } catch (e) {
      if (mounted) setState(() => _status = "Local Load Error: $e");
    }
  }

  Future<void> _initSheetsInBackground() async {
    try {
      if (mounted && _status.contains("No local")) setState(() => _status = "Connecting to cloud...");
      await _sheets.init();
      
      final hasToday = await _sheets.checkTodayData();
      if (!hasToday) {
        print('🔄 No data for today. Auto-Syncing...');
        _syncCloudData();
      } else {
        print('✅ Data for today exists. Skipping auto-sync.');
        if (mounted) setState(() => _status = "Ready");
      }
    } catch (e) {
      print('⚠️ Background Init Error: $e');
    }
  }

  Future<void> _syncCloudData() async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _status = "Syncing History...";
    });

    try {
      await _sheets.syncAll();
      final records = await _sheets.fetchLocalRecords();
      records.sort((a, b) => b.date.compareTo(a.date));
      
      if (mounted) {
        setState(() {
          _records = records;
          _status = "Synced (${records.length} items)";
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Sync Complete: ${records.length} items")));
      }
      
      _triggerAIBackfill(records);

    } catch (e) {
      if (mounted) _showErrorDialog("Sync Failed: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _triggerAIBackfill(List<HealthRecord> records) async {
    try {
      final unanalyzed = records.where((r) => 
        r.type == RecordType.weight && 
        r.weight > 0 && 
        (r.insight == null || r.insight!.isEmpty)
      ).toList();

      if (unanalyzed.isEmpty) return;
      print('🤖 Found ${unanalyzed.length} records needing analysis. Processing top 3...');

      int processedCount = 0;
      for (final target in unanalyzed) {
        if (processedCount >= 3) break;
        if (!mounted) break;
        
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("🤖 AI Analyzing (${processedCount + 1}/3): ${DateFormat('MM-dd').format(target.date)}..."),
          duration: const Duration(seconds: 1),
        ));

        final historyContext = records
            .where((r) => r.type == RecordType.weight && r.weight > 0 && r.date.isBefore(target.date))
            .take(7)
            .map((r) => "${DateFormat('yyyy-MM-dd').format(r.date)}: ${r.weight}kg")
            .toList();

        final analysis = await _gemini.analyzeWeightTrend(target.weight, historyContext);
        await _sheets.addWeight(target.date, target.weight, analysis: analysis);
        processedCount++;
        await Future.delayed(const Duration(seconds: 1));
      }
      
      if (processedCount > 0) {
        final updated = await _sheets.fetchLocalRecords();
        updated.sort((a, b) => b.date.compareTo(a.date));
        if (mounted) setState(() => _records = updated);
      }
    } catch (e) {
      print('⚠️ AI Backfill Error: $e');
    }
  }

  // --- Aggregation & Summary Logic ---

  Widget _buildSummaryCard() {
    HealthRecord? startRecord;
    try {
      startRecord = _records.lastWhere((r) => r.hasInjection && r.weight > 0);
    } catch (_) {
      try {
        startRecord = _records.where((r) => r.type == RecordType.weight && r.weight > 0).last;
      } catch (_) {}
    }

    if (startRecord == null) return const SizedBox();

    final currentRecord = _records.firstWhere((r) => r.type == RecordType.weight && r.weight > 0, orElse: () => startRecord!);
    final currentWeight = currentRecord.weight;
    final totalLoss = startRecord.weight - currentWeight;
    final days = DateTime.now().difference(startRecord.date).inDays;
    final weeks = days / 7;
    final months = days / 30;
    
    // Find Latest Injection Dose
    String dose = "N/A";
    try {
      // Find first record with injection (latest)
      // Note: records are sorted DATE DESC
      final lastInjection = _records.firstWhere((r) => r.hasInjection);
      if (lastInjection.injectionDose.isNotEmpty) {
        dose = lastInjection.injectionDose;
      }
    } catch (_) {}

    // Prediction Logic
    String remainingDays = "?";
    final targetWeight = 75.0;
    
    if (days > 0 && totalLoss > 0) {
       final avgDailyLoss = totalLoss / days;
       if (currentWeight > targetWeight) {
         final remaining = currentWeight - targetWeight;
         final daysLeft = (remaining / avgDailyLoss).round();
         remainingDays = "$daysLeft days";
       } else {
         remainingDays = "Done";
       }
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.indigo.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
             // Header: Total Loss
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                      Text("Total Loss ($days days)", style: const TextStyle(color: Colors.indigo, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(
                        "${totalLoss > 0 ? '-' : '+'}${totalLoss.abs().toStringAsFixed(1)} kg", 
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.indigo)
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: Colors.indigo.shade100, borderRadius: BorderRadius.circular(12)),
                        child: Text("Dose: $dose", style: TextStyle(color: Colors.indigo.shade900, fontSize: 12, fontWeight: FontWeight.bold)),
                      )
                   ],
                 ),
                 // Comparison Table (Initial, Current, Target)
                 Column(
                   crossAxisAlignment: CrossAxisAlignment.end,
                   children: [
                     _buildCompactRow("Initial", "${startRecord!.weight}kg", "BMI ${startRecord!.bmi.toStringAsFixed(1)} (${startRecord!.bmiCategory})", onSubTap: () => _showBMIStandardsDialog(startRecord!.bmi)),
                     const SizedBox(height: 4),
                     _buildCompactRow("Current", "${currentRecord.weight}kg", "BMI ${currentRecord.bmi.toStringAsFixed(1)} (${currentRecord.bmiCategory})", onSubTap: () => _showBMIStandardsDialog(currentRecord.bmi)),
                    const SizedBox(height: 4),
                    _buildCompactRow("Target", "${targetWeight}kg", "Left: $remainingDays", highlight: true),
                   ],
                 )
               ],
             ),

            const Divider(height: 24),
            // Averages
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                 _buildMiniStat("Daily Avg", "${(totalLoss / (days < 1 ? 1 : days)).toStringAsFixed(2)}", "kg/d"),
                 Container(height: 20, width: 1, color: Colors.indigo.shade100),
                 _buildMiniStat("Weekly Avg", "${(totalLoss / (weeks < 1 ? 1 : weeks)).toStringAsFixed(1)}", "kg/w"),
                 Container(height: 20, width: 1, color: Colors.indigo.shade100),
                 _buildMiniStat("Monthly Avg", "${(totalLoss / (months < 1 ? 1 : months)).toStringAsFixed(1)}", "kg/m"),
              ],
            )
          ],
        ),
      ),
    );
  }
  
  Widget _buildCompactRow(String label, String value, String sub, {bool highlight = false, VoidCallback? onSubTap}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                Text("$label: ", style: TextStyle(fontSize: 12, color: Colors.indigo.shade700)),
                Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: highlight ? Colors.green.shade800 : Colors.indigo.shade900)),
              ],
            ),
            if (onSubTap != null)
              InkWell(
                onTap: onSubTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                  child: Row(
                    children: [
                      Text(sub, style: TextStyle(fontSize: 10, color: highlight ? Colors.green : Colors.grey.shade600, decoration: TextDecoration.underline)),
                      const SizedBox(width: 4),
                      Icon(Icons.info_outline, size: 10, color: Colors.grey.shade600)
                    ],
                  ),
                ),
              )
            else
              Text(sub, style: TextStyle(fontSize: 10, color: highlight ? Colors.green : Colors.grey.shade600)),
          ],
        )
      ],
    );
  }

  void _showBMIStandardsDialog(double currentBMI) {
    showDialog(
      context: context, 
      builder: (ctx) => AlertDialog(
        title: const Text("BMI 参考标准 (WHO)", style: TextStyle(fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildBMIStdRow("< 18.5", "偏瘦", currentBMI < 18.5),
            _buildBMIStdRow("18.5 - 24.9", "正常", currentBMI >= 18.5 && currentBMI <= 24.9),
            _buildBMIStdRow("25.0 - 29.9", "超重", currentBMI >= 25.0 && currentBMI <= 29.9),
            _buildBMIStdRow("30.0 - 34.9", "轻度肥胖", currentBMI >= 30.0 && currentBMI <= 34.9),
            _buildBMIStdRow("35.0 - 39.9", "中度肥胖", currentBMI >= 35.0 && currentBMI <= 39.9),
            _buildBMIStdRow(">= 40.0", "重度肥胖", currentBMI >= 40.0),
          ],
        ),
        actions: [TextButton(child: const Text("OK"), onPressed: () => Navigator.pop(ctx))],
      )
    );
  }

  Widget _buildBMIStdRow(String range, String label, bool isActive) {
    return Container(
      color: isActive ? Colors.indigo.shade50 : null,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(range, style: TextStyle(fontWeight: isActive ? FontWeight.bold : FontWeight.normal, fontSize: 13)),
          Text(label, style: TextStyle(fontWeight: isActive ? FontWeight.bold : FontWeight.normal, color: isActive ? Colors.indigo : Colors.grey.shade800, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildMiniStat(String label, String value, String unit) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.indigo)),
        Text(unit, style: const TextStyle(fontSize: 10, color: Colors.grey)),
      ],
    );
  }

  // --- View Helpers ---

  List<dynamic> _getFilteredList() {
    if (_viewMode == ViewMode.daily) {
      return _records; 
    }

    final weights = _records.where((r) => r.type == RecordType.weight).toList();
    if (weights.isEmpty) return [];

    Map<String, List<HealthRecord>> groups = {};
    
    for (var r in weights) {
      String key = "";
      if (_viewMode == ViewMode.weekly) {
        final d = r.date;
        final daysToAdd = 6 - (d.weekday % 7); // Sat(6)->0
        final saturday = d.add(Duration(days: daysToAdd));
        key = DateFormat('yyyy-MM-dd').format(saturday);
      } else {
        key = DateFormat('yyyy-MM').format(r.date);
      }
      groups.putIfAbsent(key, () => []).add(r);
    }

    List<Map<String, dynamic>> aggregated = [];
    groups.forEach((key, list) {
      double sum = 0;
      for (var r in list) sum += r.weight;
      double avg = sum / list.length;
      
      aggregated.add({
        'key': key,
        'avgWeight': avg,
        'count': list.length,
        'firstDate': list.last.date, 
        'lastDate': list.first.date,
        'records': list
      });
    });

    aggregated.sort((a, b) => b['key'].compareTo(a['key']));
    return aggregated;
  }

  Widget _buildAggregatedItem(Map<String, dynamic> item, Map<String, dynamic>? prevItem) {
    final avg = item['avgWeight'] as double;
    final count = item['count'] as int;
    final firstDate = item['firstDate'] as DateTime;
    final lastDate = item['lastDate'] as DateTime;
    final key = item['key'] as String;

    String title = "";
    if (_viewMode == ViewMode.weekly) {
      title = "Week Ending $key";
    } else {
      title = DateFormat('MMMM yyyy').format(DateTime.parse("$key-01"));
    }

    String? diffStr;
    if (prevItem != null) {
      final prevAvg = prevItem['avgWeight'] as double;
      final diff = prevAvg - avg; // Positive = Loss
      diffStr = "${diff > 0 ? '-' : '+'}${diff.abs().toStringAsFixed(1)} kg";
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      color: Colors.grey.shade100,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.teal.shade200,
          child: Text("${count}d", style: const TextStyle(fontSize: 12, color: Colors.white)),
        ),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            if (diffStr != null)
              Container(
                 padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                 decoration: BoxDecoration(
                   color: (diffStr.contains('-')) ? Colors.green.shade50 : Colors.red.shade50,
                   borderRadius: BorderRadius.circular(4),
                   border: Border.all(color: (diffStr.contains('-')) ? Colors.green.shade200 : Colors.red.shade200)
                 ),
                 child: Text(diffStr, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: (diffStr.contains('-')) ? Colors.green.shade800 : Colors.red.shade800)),
               )
          ],
        ),
        subtitle: Text(
          "${DateFormat('MM/dd').format(firstDate)} - ${DateFormat('MM/dd').format(lastDate)}",
          style: const TextStyle(fontSize: 12)
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text("${avg.toStringAsFixed(1)} kg", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const Text("Avg", style: TextStyle(fontSize: 10, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  // --- Main Build ---

  @override
  Widget build(BuildContext context) {
    final displayList = _getFilteredList();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Health Monitor"),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => _syncCloudData())
        ],
      ),
      body: Column(
        children: [
          // Status Bar
          Container(
            padding: const EdgeInsets.all(8),
            color: Colors.teal.shade50,
            width: double.infinity,
            alignment: Alignment.center,
            child: Text(_status, style: TextStyle(fontSize: 12, color: Colors.teal.shade800)),
          ),

          // Log Buttons
          if (_isInit)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickAndAnalyze,
                      icon: const Icon(Icons.camera_alt, size: 18),
                      label: const Text("Meal"),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _showWeightDialog,
                      icon: const Icon(Icons.monitor_weight, size: 18),
                      label: const Text("Weight"),
                      style: FilledButton.styleFrom(backgroundColor: Colors.teal),
                    ),
                  ),
                ],
              ),
            ),
            
          // Summary Card
          if (_records.isNotEmpty) _buildSummaryCard(),

          // View Toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: SegmentedButton<ViewMode>(
              segments: const [
                ButtonSegment(value: ViewMode.daily, label: Text('Daily')),
                ButtonSegment(value: ViewMode.weekly, label: Text('Weekly')),
                ButtonSegment(value: ViewMode.monthly, label: Text('Monthly')),
              ],
              selected: {_viewMode},
              onSelectionChanged: (Set<ViewMode> newSelection) {
                setState(() => _viewMode = newSelection.first);
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: MaterialStateProperty.all(const TextStyle(fontSize: 12)),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // List
          Expanded(
            child: displayList.isEmpty 
              ? const Center(child: Text("No records")) 
              : ListView.builder(
                  itemCount: displayList.length > 50 ? 50 : displayList.length,
                  itemBuilder: (ctx, i) {
                    final item = displayList[i];
                    
                    if (item is Map<String, dynamic>) {
                      // Pass Previous Item for Diff Calculation
                      Map<String, dynamic>? prev;
                      if (i + 1 < displayList.length) {
                        final next = displayList[i+1];
                        if (next is Map<String, dynamic>) prev = next;
                      }
                      return _buildAggregatedItem(item, prev);
                    } else if (item is HealthRecord) {
                      // Daily Item
                      HealthRecord? prev;
                      for (int j = i + 1; j < _records.length; j++) {
                         if (_records[j].type == RecordType.weight && _records[j].weight > 0) {
                           prev = _records[j];
                           break;
                         }
                      }
                      return _buildDailyItem(item, prev);
                    }
                    return const SizedBox();
                  },
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyItem(HealthRecord r, HealthRecord? previous) {
    final isWeight = r.type == RecordType.weight;
    Color statusColor = Colors.grey;
    IconData statusIcon = Icons.help_outline;
    
    if (isWeight) {
      switch (r.statusType) {
        case StatusType.normal: statusColor = Colors.green; statusIcon = Icons.sentiment_satisfied_alt; break;
        case StatusType.rapid: statusColor = Colors.amber; statusIcon = Icons.sentiment_very_satisfied; break;
        case StatusType.fluctuation: statusColor = Colors.blueGrey; statusIcon = Icons.sentiment_neutral; break;
        case StatusType.rebound: statusColor = Colors.redAccent; statusIcon = Icons.sentiment_dissatisfied; break;
        case StatusType.plateau: statusColor = Colors.grey; statusIcon = Icons.horizontal_rule; break;
        default: statusColor = Colors.grey.shade400;
      }
    } else {
      statusColor = Colors.orange.shade300;
      statusIcon = Icons.restaurant;
    }

    String dateDisplay;
    if (isWeight) {
      dateDisplay = DateFormat('MM-dd').format(r.date);
    } else {
      final datePart = DateFormat('MM-dd').format(r.date);
      final timePart = DateFormat('HH:mm').format(r.date);
      
      final showTime = timePart != '00:00';
      final showCal = r.calories != null && r.calories! > 0;
      
      dateDisplay = datePart;
      if (showTime) dateDisplay += ' $timePart';
      if (showCal) dateDisplay += '  🔥 ${r.calories!.toInt()}';
    }

    String? changeStr;
    if (isWeight && previous != null) {
      final diff = r.weight - previous.weight; // Current - Previous (Neg = Loss)
      // Always show change vs previous record
      changeStr = "${diff > 0 ? '+' : ''}${diff.toStringAsFixed(1)} kg";
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ExpansionTile(
        leading: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              backgroundColor: statusColor.withOpacity(0.2),
              child: Icon(statusIcon, color: statusColor),
            ),
            if (r.hasInjection) ...[
              const SizedBox(width: 4),
              const Text("💉", style: TextStyle(fontSize: 16)),
            ]
          ],
        ),
        title: Row(
           mainAxisAlignment: MainAxisAlignment.spaceBetween,
           children: [
             Row(
               children: [
                 Text(dateDisplay, style: const TextStyle(fontWeight: FontWeight.bold)),
                 const SizedBox(width: 8),
                 Text(isWeight ? '${r.weight}kg' : (r.title ?? 'Meal')),
               ],
             ),
             if (changeStr != null)
               Container(
                 padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                 decoration: BoxDecoration(
                   color: (changeStr.contains('+')) ? Colors.red.shade50 : Colors.green.shade50,
                   borderRadius: BorderRadius.circular(4),
                   border: Border.all(color: (changeStr.contains('+')) ? Colors.red.shade200 : Colors.green.shade200)
                 ),
                 child: Text(changeStr, style: TextStyle(fontSize: 10, color: (changeStr.contains('+')) ? Colors.red.shade800 : Colors.green.shade800)),
               )
           ],
        ),
        subtitle: Text(
          isWeight 
            ? "BMI: ${r.bmi.toStringAsFixed(1)} (${r.bmiCategory})${r.insight != null && r.insight!.isNotEmpty ? ' | ${r.insight!.split('\n').first}' : ''}"
            : (r.insight != null && r.insight!.isNotEmpty ? r.insight!.split('\n').first : "Logged"),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (r.imageUrl != null && r.imageUrl!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: FutureBuilder<String>(
                        future: _storage.getSignedUrl(r.imageUrl!),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.active || snapshot.connectionState == ConnectionState.waiting) {
                            return Container(height: 200, color: Colors.grey.shade200, child: const Center(child: CircularProgressIndicator()));
                          }
                          if (snapshot.hasError || !snapshot.hasData) {
                             return Container(height: 200, color: Colors.grey.shade200, child: const Center(child: Icon(Icons.broken_image, color: Colors.grey))); 
                          }
                          return Image.network(
                            snapshot.data!,
                            height: 200, width: double.infinity, fit: BoxFit.cover,
                            errorBuilder: (c, o, s) {
                              print('❌ Image Widget Error for ${snapshot.data}: $o');
                              if (s != null) print('Stack: $s');
                              return const Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.broken_image, color: Colors.grey),
                                  Text("Load Failed", style: TextStyle(color: Colors.grey, fontSize: 10)),
                                ],
                              );
                            },
                          );
                        }
                      ),
                    ),
                  ),
                Text(r.insight ?? "No Code Analysis", style: const TextStyle(fontSize: 14, height: 1.5)),
                if (r.hasInjection && r.injectionDose.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top:8.0),
                    child: Text("Injection Info: ${r.injectionDose}", style: const TextStyle(color: Colors.indigo)),
                  )
              ],
            ),
          )
        ],
      ),
    );
  }

  // --- Existing Helpers (Pick, Dialogs) ---
  Future<void> _pickAndAnalyze() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    final XFile? photo = await _picker.pickImage(source: source, imageQuality: 70, maxWidth: 384);
    if (photo == null) return;
    
    setState(() => _status = "Analyzing with Gemini...");
    try {
      final bytes = await photo.readAsBytes();
      final analysis = await _gemini.analyzeImage(bytes);
      if (!mounted) return;
      await _showConfirmationDialog(analysis, bytes);
    } catch (e) {
      _showErrorDialog(e.toString());
    } finally {
      if (mounted) setState(() => _status = "Ready");
    }
  }

  Future<void> _showConfirmationDialog(Map<String, dynamic> analysis, Uint8List imageBytes) async {
    String type = _guessMealType();
    DateTime date = DateTime.now();
    final noteController = TextEditingController(text: analysis['conclusion']);
    bool isSaving = false; // Add local state for dialog
    
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("Analysis Result"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.memory(imageBytes, height: 150, fit: BoxFit.cover),
                  const SizedBox(height: 10),
                  TextField(controller: noteController, decoration: const InputDecoration(labelText: "Food Name")),
                  const SizedBox(height: 10),
                  // Date & Type Selectors
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () async {
                            final d = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now(), initialDate: date);
                            if (d != null) setStateDialog(() => date = d);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: "Date", border: OutlineInputBorder(), contentPadding: EdgeInsets.all(8)),
                            child: Text("${date.month}/${date.day}", style: const TextStyle(fontSize: 14)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: type,
                          decoration: const InputDecoration(labelText: "Type", border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 0)),
                          items: ["Breakfast", "Lunch", "Dinner", "Snack"].map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 14)))).toList(),
                          onChanged: (v) {
                            if (v != null) setStateDialog(() => type = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text("🔥 Calories: ${analysis['calories']}"),
                  const SizedBox(height: 4),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 150),
                    child: SingleChildScrollView(
                      child: Text("📝 ${analysis['reasoning']}", style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(child: const Text("Cancel"), onPressed: isSaving ? null : () => Navigator.of(ctx).pop()),
              FilledButton(
                onPressed: isSaving ? null : () async {
                  setStateDialog(() => isSaving = true);
                  // Pop immediately to prevent double submission, logic runs in background? 
                  // No, wait for it to finish so we can handle errors or show progress.
                  // Actually, let's keep dialog open with spinner.
                  
                  await _saveToSheets(type: type, conclusion: noteController.text, analysis: analysis, date: date, imageBytes: imageBytes);
                  if (context.mounted) Navigator.of(ctx).pop();
                },
                child: isSaving 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text("Confirm & Save"),
              ),
            ],
          );
        }
      ),
    );
  }

  Future<void> _saveToSheets({required String type, required String conclusion, required Map<String, dynamic> analysis, DateTime? date, Uint8List? imageBytes}) async {
    String imageUrl = '';
    
    if (imageBytes != null) {
      if (mounted) setState(() => _status = "Uploading Image...");
      final url = await _storage.uploadImage(imageBytes);
      if (url != null) imageUrl = url;
    }

    if (mounted) setState(() => _status = "Saving to Cloud...");
    final success = await _sheets.addMeal(
      type: type, conclusion: conclusion, summary: analysis['reasoning'] ?? '', analysisJson: jsonEncode(analysis), imageUrl: imageUrl, date: date
    );
    if (success) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Saved Successfully!")));
        // Refresh local list to show the new meal immediately
        final updated = await _sheets.fetchLocalRecords();
        // Sort: Latest first
        updated.sort((a, b) => b.date.compareTo(a.date));
        setState(() => _records = updated);
      }
    } else {
      _showErrorDialog("Failed to save row to Sheets.");
    }
    if (mounted) setState(() => _status = "Ready");
  }

  String _guessMealType() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "Breakfast";
    if (hour < 18) return "Lunch";
    return "Dinner";
  }

  void _showErrorDialog(String msg) {
    showDialog(context: context, builder: (ctx) => AlertDialog(title: const Text("Error"), content: Text(msg)));
  }

  Future<void> _showWeightDialog() async {
    double? weight;
    DateTime date = DateTime.now();
    final weightController = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("Log Weight"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: weightController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: "Weight (kg)", suffixText: "kg", border: OutlineInputBorder()),
                  onChanged: (val) {
                    setStateDialog(() { weight = double.tryParse(val); });
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Text("Date: "),
                    TextButton(
                      child: Text("${date.year}-${date.month}-${date.day}"),
                      onPressed: () async {
                         final d = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now());
                         if (d != null) setStateDialog(() => date = d);
                      },
                    )
                  ],
                )
              ],
            ),
            actions: [
              TextButton(child: const Text("Cancel"), onPressed: () => Navigator.pop(ctx)),
              FilledButton(
                onPressed: (weight == null || weight! <= 0) ? null : () async {
                  Navigator.pop(ctx);
                  await _saveWeight(date, weight!);
                }, 
                child: const Text("Save")
              ),
            ],
          );
        }
      ),
    );
  }

  Future<void> _showInjectionDialog() async {
    String selectedDose = "2.5mg";
    DateTime date = DateTime.now();
    final doses = ["2.5mg", "5mg", "7.5mg", "10mg"];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            title: const Text("Log Injection"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedDose,
                  decoration: const InputDecoration(labelText: "Dosage", border: OutlineInputBorder()),
                  items: doses.map((d) => DropdownMenuItem(value: d, child: Text(d))).toList(),
                  onChanged: (val) {
                    if (val != null) setStateDialog(() => selectedDose = val);
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Text("Date: "),
                    TextButton(
                      child: Text("${date.year}-${date.month}-${date.day}"),
                      onPressed: () async {
                         final d = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime.now());
                         if (d != null) setStateDialog(() => date = d);
                      },
                    )
                  ],
                )
              ],
            ),
            actions: [
              TextButton(child: const Text("Cancel"), onPressed: () => Navigator.pop(ctx)),
              FilledButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _saveInjection(date, selectedDose);
                }, 
                child: const Text("Save")
              ),
            ],
          );
        }
      ),
    );
  }

  Future<void> _saveInjection(DateTime date, String dose) async {
     try {
       setState(() => _status = "Saving Injection...");
       final success = await _sheets.addInjection(date, dose);
       if (success) {
         if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Injection Saved!")));
         _loadLocalData();
       } else {
         _showErrorDialog("Failed to save injection.");
       }
     } catch (e) {
       _showErrorDialog("Error: $e");
     } finally {
       if (mounted) setState(() => _status = "Ready");
     }
  }

  Future<void> _saveWeight(DateTime date, double weight) async {
    try {
      if (!mounted) return;
      setState(() => _status = "Fetching local history...");
      final historyRecords = await _sheets.fetchLocalRecords();
      // FIX: Sort DESC so we get NEWEST history 
      historyRecords.sort((a, b) => b.date.compareTo(a.date));
      
      final recent = historyRecords.where((r) => r.type == RecordType.weight && r.weight > 0).toList();
      final historyContext = recent.take(7).map((r) => "${DateFormat('yyyy-MM-dd').format(r.date)}: ${r.weight}kg").toList();
      setState(() => _status = "Analyzing trend (Gemini Pro)...");
      final analysis = await _gemini.analyzeWeightTrend(weight, historyContext);
      setState(() => _status = "Saving to Cloud...");
      final success = await _sheets.addWeight(date, weight, analysis: analysis);
      if (success) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Saved! Analysis: $analysis"), duration: const Duration(seconds: 4)));
        _loadLocalData(); 
      } else {
        _showErrorDialog("Failed to save weight.");
      }
    } catch (e) {
      _showErrorDialog("Process Error: $e");
    } finally {
      if (mounted) setState(() => _status = "Ready");
    }
  }
}
