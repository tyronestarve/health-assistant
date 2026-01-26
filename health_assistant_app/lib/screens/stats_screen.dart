import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:health_assistant_app/models/health_record.dart';
import 'package:health_assistant_app/services/sheets_service.dart';

enum StatsViewMode { daily, weekly, monthly }

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final SheetsService _sheets = SheetsService();
  List<HealthRecord> _allRecords = [];
  bool _isLoading = true;
  String? _error;
  StatsViewMode _viewMode = StatsViewMode.daily;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final data = await _sheets.fetchLocalRecords();
      // Sort older to newer for charts
      data.sort((a, b) => a.date.compareTo(b.date));
      setState(() {
        _allRecords = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  // Aggregate Data based on ViewMode
  List<HealthRecord> _getProcessedData() {
    final weights = _allRecords.where((r) => r.weight > 0).toList();
    if (weights.isEmpty) return [];

    if (weights.isEmpty) return [];

    Map<String, List<HealthRecord>> groups = {};
    for (var r in weights) {
      String key = "";
      if (_viewMode == StatsViewMode.daily) {
        key = DateFormat('yyyy-MM-dd').format(r.date);
      } else if (_viewMode == StatsViewMode.weekly) {
        // Group by Week Ending Saturday
        final d = r.date;
        final daysToAdd = 6 - (d.weekday % 7);
        final saturday = d.add(Duration(days: daysToAdd));
        key = DateFormat('yyyy-MM-dd').format(saturday);
      } else {
        // Group by Month
        key = DateFormat('yyyy-MM').format(r.date);
      }
      groups.putIfAbsent(key, () => []).add(r);
    }

    List<HealthRecord> points = [];
    groups.forEach((key, list) {
      double sumW = 0;
      double sumBMI = 0;
      int bmiCount = 0;
      for (var r in list) {
        sumW += r.weight;
        if (r.bmi > 0) {
          sumBMI += r.bmi;
          bmiCount++;
        }
      }
      double avgW = sumW / list.length;
      double avgBMI = bmiCount > 0 ? sumBMI / bmiCount : 0.0;
      
      DateTime date;
      if (_viewMode == StatsViewMode.monthly) {
        date = DateTime.parse("$key-01").add(const Duration(days: 15)); 
      } else {
        date = DateTime.parse(key);
      }

      points.add(HealthRecord(
        date: date,
        type: RecordType.weight,
        weight: avgW,
        bmi: avgBMI,
        hasInjection: false
      ));
    });

    // Sort by date ASC
    points.sort((a, b) => a.date.compareTo(b.date));
    return points;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Text('Error: $_error'));
    if (_allRecords.isEmpty) return const Center(child: Text('No data found'));

    final processedData = _getProcessedData();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
        actions: [
          IconButton(onPressed: _loadData, icon: const Icon(Icons.refresh))
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // View Toggle
            SegmentedButton<StatsViewMode>(
              segments: const [
                ButtonSegment(value: StatsViewMode.daily, label: Text('Daily')),
                ButtonSegment(value: StatsViewMode.weekly, label: Text('Weekly')),
                ButtonSegment(value: StatsViewMode.monthly, label: Text('Monthly')),
              ],
              selected: {_viewMode},
              onSelectionChanged: (Set<StatsViewMode> newSelection) {
                setState(() => _viewMode = newSelection.first);
              },
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: MaterialStateProperty.all(const TextStyle(fontSize: 12)),
              ),
            ),
            const SizedBox(height: 20),

            _buildChartTitle('Weight Trend (kg)'),
            const SizedBox(height: 10),
            _buildWeightChart(processedData),
            
            const SizedBox(height: 30),
            
            _buildChartTitle('BMI Trend'),
            const SizedBox(height: 10),
            _buildBMIChart(processedData),
          ],
        ),
      ),
    );
  }

  Widget _buildChartTitle(String title) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  // Helper for Indicators (Min, Max, Last)
  List<ShowingTooltipIndicators> _buildIndicators(List<HealthRecord> data, List<LineChartBarData> bars) {
    if (data.isEmpty) return [];

    final List<int> indices = [];
    
    // If few points, show all
    if (data.length < 15) {
      indices.addAll(List.generate(data.length, (i) => i));
    } else {
      // Find Min, Max, Last
      double minVal = double.maxFinite;
      double maxVal = -double.maxFinite;
      int minIdx = 0;
      int maxIdx = 0;

      for (int i = 0; i < data.length; i++) {
        double val = (bars[0].spots[i].y);
        if (val < minVal) { minVal = val; minIdx = i; }
        if (val > maxVal) { maxVal = val; maxIdx = i; }
      }
      
      indices.add(data.length - 1); // Last
      if (!indices.contains(minIdx)) indices.add(minIdx);
      if (!indices.contains(maxIdx)) indices.add(maxIdx);
    }

    return indices.map((i) {
      return ShowingTooltipIndicators([
        LineBarSpot(bars[0], 0, bars[0].spots[i]),
      ]);
    }).toList();
  }

  LineTouchData _buildLineTouchData() {
    return LineTouchData(
      enabled: true,
      handleBuiltInTouches: true,
      getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
        return spotIndexes.map((spotIndex) {
          return TouchedSpotIndicatorData(
            const FlLine(color: Colors.blueGrey, strokeWidth: 2), // Indicator Line
            FlDotData(
              getDotPainter: (spot, percent, barData, index) {
                 return FlDotCirclePainter(radius: 6, color: Colors.blue, strokeWidth: 2, strokeColor: Colors.white);
              },
            ),
          );
        }).toList();
      },
      touchTooltipData: LineTouchTooltipData(
        getTooltipColor: (_) => Colors.blueAccent.withOpacity(0.8),
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipItems: (List<LineBarSpot> touchedBarSpots) {
          return touchedBarSpots.map((barSpot) {
            return LineTooltipItem(
              barSpot.y.toStringAsFixed(1),
              const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            );
          }).toList();
        },
      ),
    );
  }

  Widget _buildWeightChart(List<HealthRecord> data) {
    if (data.isEmpty) return const Center(child: Text("Not enough data"));

    double minW = 1000;
    double maxW = 0;
    for (var r in data) {
      if (r.weight < minW) minW = r.weight;
      if (r.weight > maxW) maxW = r.weight;
    }
    
    if (minW > 75) minW = 75;
    if (maxW < 75) maxW = 75;

    minW -= 2;
    maxW += 2;

    final barData = LineChartBarData(
      spots: data.asMap().entries.map((e) {
        return FlSpot(e.key.toDouble(), e.value.weight);
      }).toList(),
      dotData: const FlDotData(show: true),
      belowBarData: BarAreaData(show: true, color: Colors.blue.withOpacity(0.1)),
      color: Colors.blue, 
      barWidth: 3,
    );

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          minY: minW,
          maxY: maxW,
          lineTouchData: _buildLineTouchData(),
          showingTooltipIndicators: _buildIndicators(data, [barData]),
          gridData: const FlGridData(show: true),
          extraLinesData: ExtraLinesData(
             horizontalLines: [
              HorizontalLine(
                y: 75.0,
                color: Colors.green.withOpacity(0.5),
                strokeWidth: 2,
                dashArray: [5, 5],
                label: HorizontalLineLabel(show: true, alignment: Alignment.topRight, labelResolver: (_) => 'Target: 75kg', style: const TextStyle(color: Colors.green, fontSize: 10)),
              ),
             ]
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= data.length) return const SizedBox();
                  
                  int interval = 1;
                  if (data.length > 20) interval = 5;
                  else if (data.length > 10) interval = 2;

                  if (index % interval != 0 && index != data.length - 1) return const SizedBox();
                  
                  final date = data[index].date;
                  String dateStr = DateFormat('MM/dd').format(date);
                  if (_viewMode == StatsViewMode.monthly) dateStr = DateFormat('MMM').format(date);
                  
                  return Padding(padding: const EdgeInsets.only(top: 8.0), child: Text(dateStr, style: const TextStyle(fontSize: 10)));
                },
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: true),
          lineBarsData: [barData],
        ),
      ),
    );
  }

  Widget _buildBMIChart(List<HealthRecord> data) {
    final validData = data.where((r) => r.bmi > 0).toList();
    if (validData.isEmpty) return const SizedBox();

    double minB = 100;
    double maxB = 0;
    for (var r in validData) {
      if (r.bmi < minB) minB = r.bmi;
      if (r.bmi > maxB) maxB = r.bmi;
    }
    
    if (minB > 24) minB = 24;
    if (maxB < 24) maxB = 24;

    minB -= 1;
    maxB += 1;

    final barData = LineChartBarData(
      spots: validData.asMap().entries.map((e) {
        return FlSpot(e.key.toDouble(), e.value.bmi);
      }).toList(),
      isCurved: true,
      color: Colors.green,
      barWidth: 3,
      dotData: const FlDotData(show: true),
      belowBarData: BarAreaData(show: true, color: Colors.green.withOpacity(0.1)),
    );

    return SizedBox(
      height: 250,
      child: LineChart(
        LineChartData(
          minY: minB,
          maxY: maxB,
          lineTouchData: _buildLineTouchData(),
          showingTooltipIndicators: _buildIndicators(validData, [barData]),
          gridData: const FlGridData(show: true),
          extraLinesData: ExtraLinesData(
             horizontalLines: [
              HorizontalLine(
                y: 24.0,
                color: Colors.green.withOpacity(0.5),
                strokeWidth: 2,
                dashArray: [5, 5],
                label: HorizontalLineLabel(show: true, alignment: Alignment.topRight, labelResolver: (_) => 'Normal: 24.0', style: const TextStyle(color: Colors.green, fontSize: 10)),
              ),
             ]
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= validData.length) return const SizedBox();
                  
                  int interval = 1;
                  if (validData.length > 20) interval = 5;
                  else if (validData.length > 10) interval = 2;

                  if (index % interval != 0 && index != validData.length - 1) return const SizedBox();
                  final date = validData[index].date;
                  String dateStr = DateFormat('MM/dd').format(date);
                  if (_viewMode == StatsViewMode.monthly) dateStr = DateFormat('MMM').format(date);

                  return Padding(padding: const EdgeInsets.only(top: 8.0), child: Text(dateStr, style: const TextStyle(fontSize: 10)));
                },
              ),
            ),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: true),
          lineBarsData: [barData],
        ),
      ),
    );
  }
}
