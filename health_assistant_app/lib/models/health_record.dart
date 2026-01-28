enum RecordType { weight, meal }
enum StatusType { normal, rapid, fluctuation, rebound, plateau, unknown }

class HealthRecord {
  final DateTime date;
  final RecordType type;
  
  // Weight Specific
  final double weight;
  final double bmi;
  final double height;
  final bool hasInjection;
  final String injectionDose;
  final String injectionSite;
  
  // Meal Specific
  final double? calories;
  final String? title; 
  final String? imageUrl; // New: Image URL

  // Common
  String? note;
  String? insight;

  HealthRecord({
    required this.date,
    required this.type,
    this.weight = 0.0,
    this.bmi = 0.0,
    this.height = 0.0,
    this.hasInjection = false,
    this.injectionDose = '',
    this.injectionSite = '',
    this.calories,
    this.title,
    this.imageUrl,
    this.note,
    this.insight,
  });

  // Helper to determine Status Icon Color based on Insight Text
  StatusType get statusType {
    if (insight == null || insight!.isEmpty) return StatusType.unknown;
    
    // Simple logic: Check for keywords in "Title" part of insight 
    // Format: "Title: Detail"
    final lower = insight!.toLowerCase();
    
    if (lower.contains('正常减重') || lower.contains('normal loss')) return StatusType.normal;
    if (lower.contains('快速减重') || lower.contains('rapid loss') || lower.contains('高效减重')) return StatusType.rapid;
    if (lower.contains('数值波动') || lower.contains('fluctuation') || lower.contains('rebound') || lower.contains('反弹')) return StatusType.fluctuation;
    if (lower.contains('平台期') || lower.contains('plateau') || lower.contains('数值持平')) return StatusType.plateau;
    
    return StatusType.unknown;
  }

  String get bmiCategory {
    if (bmi <= 0) return "";
    if (bmi < 18.5) return "偏瘦";
    if (bmi < 24.9) return "正常";
    if (bmi < 29.9) return "超重";
    if (bmi < 34.9) return "轻度肥胖";
    if (bmi < 39.9) return "中度肥胖";
    return "重度肥胖";
  }

  factory HealthRecord.fromWeightRow(List<String> row) {
    if (row.length < 6) throw Exception("Invalid row length");

    final dateStr = row[0];
    final height = double.tryParse(row[1]) ?? 0.0;
    final injection = row[2];
    final weight = double.tryParse(row[3]) ?? 0.0;
    final bmi = double.tryParse(row[5]) ?? 0.0;

    DateTime date;
    try {
      date = DateTime.parse(dateStr); 
    } catch (_) {
      date = DateTime.now(); 
    }

    return HealthRecord(
      date: date,
      type: RecordType.weight,
      weight: weight,
      bmi: bmi,
      height: height,
      hasInjection: injection.isNotEmpty,
    );
  }
}
