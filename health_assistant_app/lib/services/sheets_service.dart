import 'package:flutter/services.dart' show rootBundle;
import 'package:gsheets/gsheets.dart';
import 'package:intl/intl.dart';
import 'package:health_assistant_app/models/health_record.dart';
import 'package:health_assistant_app/services/database_helper.dart';
import 'dart:convert';

class SheetsService {
  // Your Spreadsheet ID
  static const _spreadsheetId = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';
  static const _sheetTitle = 'Meals';

  GSheets? _gsheets;
  Spreadsheet? _spreadsheet;
  Worksheet? _mealSheet;

  bool get isInitialized => _mealSheet != null;

  /// Initialize connection using the bundled Service Account JSON
  Future<void> init() async {
    try {
      final credentialString = await rootBundle.loadString('assets/service_account.json');
      _gsheets = GSheets(credentialString);
      
      _spreadsheet = await _gsheets!.spreadsheet(_spreadsheetId);
      _mealSheet = _spreadsheet!.worksheetByTitle(_sheetTitle); // Try to get 'Meals' sheet
      
      // If 'Meals' sheet doesn't exist, we could auto-create it, 
      // but for now we assume it exists as per Web version.
      // If 'Meals' sheet doesn't exist, auto-create it with correct headers
      if (_mealSheet == null) {
        print('⚠️ Sheet "$_sheetTitle" not found. Creating...');
        try {
          _mealSheet = await _spreadsheet!.addWorksheet(_sheetTitle);
          // Insert Headers (8 Columns)
          await _mealSheet!.values.insertRow(1, [
            'Date', 'Type', 'Time', 'Conclusion', 
            'Analysis JSON', 'Summary', 'Image URL', 'Timestamp'
          ]);
          print('✅ Created "$_sheetTitle" sheet with headers and linked.');
        } catch (e) {
          print('❌ Failed to create sheet: $e');
          rethrow;
        }
      }

      print('✅ Sheets Connected: $_spreadsheetId');
    } catch (e) {
      print('❌ Sheets Init Error: $e');
      rethrow;
    }
  }

  /// Append a new meal record
  /// Columns: Date | Type | Time | Conclusion | JSON(Analysis) | Summary | ImageURL | Timestamp
  Future<bool> addMeal({
    required String type,
    required String conclusion,
    required String summary,
    required String analysisJson,
    String? imageUrl,
    DateTime? date,
  }) async {
    if (_mealSheet == null) await init();

    final now = date ?? DateTime.now();
    // Normalize to minutes to match syncRemoteMeals parsing (Sheets doesn't have seconds/ms)
    final cleanDate = DateTime(now.year, now.month, now.day, now.hour, now.minute);
    
    final dateStr = DateFormat('yyyy-MM-dd').format(cleanDate);
    final timeStr = DateFormat('HH:mm').format(cleanDate);
    final timestamp = cleanDate.toIso8601String();

    try {
      await _mealSheet!.values.appendRow([
        dateStr,           // A: Date
        type,              // B: Type
        timeStr,           // C: Time
        conclusion,        // D: Conclusion (Short)
        analysisJson,      // E: JSON Details
        summary,           // F: Reasoning/Summary
        imageUrl ?? '',    // G: Image URL
        timestamp          // H: Timestamp
      ]);
      
      // Sync local immediately with MATCHING timestamp
      await DatabaseHelper.instance.upsertRecord(HealthRecord(
        date: cleanDate,
        type: RecordType.meal,
        title: type,
        insight: summary,
      ));
      
      return true;
    } catch (e) {
      print('❌ Add Meal Error: $e');
      return false;
    }
  }

  /// Public: Get records from Local DB (Fast)
  Future<List<HealthRecord>> fetchLocalRecords() async {
    return await DatabaseHelper.instance.getAllRecords();
  }

  /// Sync BOTH Weight and Meals to Local DB
  Future<List<HealthRecord>> syncAll() async {
    await syncRemoteWeight();
    await syncRemoteMeals();
    return await fetchLocalRecords();
  }

  /// Sync Weight Records
  Future<void> syncRemoteWeight() async {
    if (_spreadsheet == null) await init();

    try {
      final sheet = _spreadsheet!.worksheetByTitle('工作表1');
      if (sheet == null) return;
      
      final allRows = await sheet.values.allRows(fromRow: 5);
      print('🔍 Fetched ${allRows.length} Weight Rows');
      
      final records = allRows.map((row) {
        final dateString = row.length > 2 ? row[2] : '';
        if (dateString.isEmpty) return null;

        final injectionDose = row.length > 4 ? row[4] : '';
        double weight = double.tryParse(row.length > 5 ? row[5] : '0') ?? 0.0;
        double bmi = double.tryParse(row.length > 7 ? row[7] : '0') ?? 0.0;
        String analysis = row.length > 9 ? row[9] : '';
        String injectionSite = row.length > 10 ? row[10] : '';

        if (weight <= 0 && injectionDose.isEmpty) return null; // Skip if empty

        DateTime? date;
        final serial = double.tryParse(dateString);
        if (serial != null) {
          date = DateTime(1899, 12, 30).add(Duration(days: serial.toInt()));
        } else {
          try { date = DateTime.tryParse(dateString.replaceAll('/', '-')); } catch(_) {}
        }
        
        if (date == null) return null;

        return HealthRecord(
          date: date,
          type: RecordType.weight,
          weight: weight,
          bmi: bmi,
          hasInjection: injectionDose.trim().isNotEmpty, 
          injectionDose: injectionDose.trim(),
          injectionSite: injectionSite.trim(),
          insight: analysis
        );
      }).whereType<HealthRecord>().toList();
      
      await DatabaseHelper.instance.replaceRecords(records, type: RecordType.weight);
      print('✅ Synced ${records.length} Weight/Injection Records');

    } catch (e) {
      print('❌ Sync Weight Error: $e');
    }
  }

  /// Sync Meal Records
  Future<void> syncRemoteMeals() async {
    if (_spreadsheet == null) await init();

    try {
      final sheet = _spreadsheet!.worksheetByTitle('Meals');
      if (sheet == null) {
        print('⚠️ "Meals" sheet not found.');
        return;
      }
      
      final allRows = await sheet.values.allRows(fromRow: 2); // Skip 1 header
      print('🔍 Fetched ${allRows.length} Meal Rows');

      final records = <HealthRecord>[];
      final seenDates = <DateTime>{};

      for (var row in allRows) {
        if (row.isEmpty) continue;
        
        final dateStr = row[0];
        final type = row.length > 1 ? row[1] : 'Meal';
        // Time parsing (Col C)
        String? timeStr;
        if (row.length > 2) timeStr = row[2];
        
        final summary = row.length > 5 ? row[5] : '';
        final imageUrl = row.length > 6 ? row[6] : null; 
        
        // Parse JSON for Calories (Col E = Index 4)
        double? calories;
        if (row.length > 4) {
          try {
            final jsonStr = row[4];
            if (jsonStr.startsWith('{')) {
              final data = jsonDecode(jsonStr);
              if (data is Map && data.containsKey('calories')) {
                 calories = (data['calories'] as num).toDouble();
              }
            }
          } catch (_) {}
        }



        DateTime? date;
        final serial = double.tryParse(dateStr);
        if (serial != null) {
          final millis = (serial * 86400000).round();
          date = DateTime(1899, 12, 30).add(Duration(milliseconds: millis));
        } else {
          try { date = DateTime.parse(dateStr); } catch (_) {}
        }
        
        if (date == null) continue;

        // Merge Time if available and NOT Serial (Serial usually has time in fraction, but if user entered manually...)
        // Actually, if Serial has fraction, date already has time.
        // If Time Column exists and is HH:mm, we might want to override?
        // Let's trust Time Column if available.
        if (timeStr != null && timeStr.contains(':')) {
           try {
             final parts = timeStr.split(':');
             // Reset to midnight of that day first?
             final midnight = DateTime(date.year, date.month, date.day);
             date = midnight.add(Duration(hours: int.parse(parts[0]), minutes: int.parse(parts[1])));
           } catch(_) {}
        }

        // COLLISION RESOLUTION
        // If exact timestamp seen, add 1 second until unique
        while (seenDates.contains(date)) {
          date = date!.add(const Duration(seconds: 1));
        }
        seenDates.add(date!);

        records.add(HealthRecord(
          date: date,
          type: RecordType.meal,
          title: type,
          insight: summary,
          imageUrl: imageUrl,
          calories: calories,
        ));
      }
      
      // Use upsert to merge with local data instead of replacing (prevents disappearing records on stale sync)
      await DatabaseHelper.instance.upsertRecords(records);
      print('✅ Synced ${records.length} Meal Records. Last: ${records.isNotEmpty ? records.last.date : "None"}');

    } catch (e) {
      print('❌ Sync Meals Error: $e');
    }
  }

  // Wrapper for backward compatibility (maps to syncAll now)
  Future<List<HealthRecord>> syncRemoteRecords() => syncAll();

  /// Check if we have data for today in Local DB
  Future<bool> checkTodayData() async {
    return await DatabaseHelper.instance.hasRecordForDate(DateTime.now());
  }

  Future<bool> addWeight(DateTime date, double weight, {String? analysis}) async {
    if (_spreadsheet == null) await init();

    // Normalize to midnight to ensure consistent Primary Key
    final normalizedDate = DateTime(date.year, date.month, date.day);

    try {
      final sheet = _spreadsheet!.worksheetByTitle('工作表1');
      if (sheet == null) return false;

      final dateStr = DateFormat('yyyy-MM-dd').format(normalizedDate);
      
      // ... (Search Logic uses dateStr, so that's fine for Sheets)
      
      // ... (Sheet Update Logic same)
      
      // Update Local DB:
      // Ensure we use normalizedDate
      
      // 1. Check if date already exists
      final dateColumn = await sheet.values.column(3, fromRow: 5);
      
      print('🔍 Searching for date: $dateStr in column C (len: ${dateColumn.length})');
      
      int targetRow = -1;
      int firstEmptyIndex = -1;

      for (int i = 0; i < dateColumn.length; i++) {
        final val = dateColumn[i];
        if (val.trim().isEmpty && firstEmptyIndex == -1) firstEmptyIndex = i;

        DateTime? rowDate;
        final serial = double.tryParse(val);
        if (serial != null) {
          rowDate = DateTime(1899, 12, 30).add(Duration(days: serial.toInt()));
        } else {
          try { rowDate = DateTime.tryParse(val.replaceAll('/', '-')); } catch(_) {}
        }
        
        if (rowDate != null && rowDate.year == normalizedDate.year && rowDate.month == normalizedDate.month && rowDate.day == normalizedDate.day) {
             targetRow = 5 + i;
             break;
        }
      }

      bool success = false;

      if (targetRow != -1) {
        // ... (Update existing)
        print('📝 Updating existing row $targetRow for $dateStr');
        await sheet.values.insertValue(weight, column: 6, row: targetRow);
        if (analysis != null) await sheet.values.insertValue(analysis, column: 10, row: targetRow);
        success = true;
      } else {
        // ... (Append)
        int insertIndex = (firstEmptyIndex != -1) ? firstEmptyIndex : dateColumn.length;
        int insertRow = 5 + insertIndex;
        print('mw Appending new record at Row $insertRow');
        await sheet.values.insertValue(dateStr, column: 3, row: insertRow);
        await sheet.values.insertValue(weight, column: 6, row: insertRow);
        if (analysis != null) await sheet.values.insertValue(analysis, column: 10, row: insertRow);
        success = true;
      }

      if (success) {
        // Fetch existing (fuzzy match by date) to merge data
        final existing = await DatabaseHelper.instance.getRecordByDate(normalizedDate);
        
        // If existing record has specific time (non-midnight), delete it to avoid dupes?
        // DatabaseHelper.getRecordByDate uses regex/like, so it returns any record for that day.
        // We should explicitly Delete the non-normalized one if we are inserting Normalized one?
        // Actually, let's just Upsert the Normalized one.
        // If `existing` comes from `getAllRecords`, it might be the 08:00 one.
        // If we upsert `Midnight`, we have two.
        // I will add `cleanup` step:
        
        if (existing != null && existing.date != normalizedDate) {
           await DatabaseHelper.instance.deleteRecord(existing.date);
        }

        await DatabaseHelper.instance.upsertRecord(HealthRecord(
          date: normalizedDate,
          type: RecordType.weight,
          weight: weight,
          bmi: 0, 
          insight: analysis,
          hasInjection: existing?.hasInjection ?? false,
          injectionDose: existing?.injectionDose ?? '',
          injectionSite: existing?.injectionSite ?? '',
        ));
      }
      return success;

    } catch (e) {
      print('❌ Add Weight Error: $e');
      return false;
    }
  }

  /// Add Injection Record
  Future<bool> addInjection(DateTime date, String dosage, {String? site}) async {
    if (_spreadsheet == null) await init();

    final normalizedDate = DateTime(date.year, date.month, date.day);

    try {
      final sheet = _spreadsheet!.worksheetByTitle('工作表1');
      if (sheet == null) return false;

      final dateStr = DateFormat('yyyy-MM-dd').format(normalizedDate);
      final dateColumn = await sheet.values.column(3, fromRow: 5);
      
      // ... (Search Logic using normalizedDate)
      int targetRow = -1;
      int firstEmptyIndex = -1;

      for (int i = 0; i < dateColumn.length; i++) {
        final val = dateColumn[i];
        if (val.trim().isEmpty && firstEmptyIndex == -1) firstEmptyIndex = i;

        DateTime? rowDate;
        final serial = double.tryParse(val);
        if (serial != null) {
          rowDate = DateTime(1899, 12, 30).add(Duration(days: serial.toInt()));
        } else {
          try { rowDate = DateTime.tryParse(val.replaceAll('/', '-')); } catch(_) {}
        }
        
        if (rowDate != null && rowDate.year == normalizedDate.year && rowDate.month == normalizedDate.month && rowDate.day == normalizedDate.day) {
           targetRow = 5 + i;
           break;
        }
      }

      if (targetRow != -1) {
        // ...
        print('📝 Updating Injection at Row $targetRow for $dateStr');
        await sheet.values.insertValue(dosage, column: 5, row: targetRow);
        if (site != null) await sheet.values.insertValue(site, column: 11, row: targetRow);
      } else {
        // ...
        int insertIndex = (firstEmptyIndex != -1) ? firstEmptyIndex : dateColumn.length;
        int insertRow = 5 + insertIndex;
        print('mw Appending Injection at Row $insertRow');
        await sheet.values.insertValue(dateStr, column: 3, row: insertRow);
        await sheet.values.insertValue(dosage, column: 5, row: insertRow);
        if (site != null) await sheet.values.insertValue(site, column: 11, row: insertRow);
      }

      // Update Local
      final existing = await DatabaseHelper.instance.getRecordByDate(normalizedDate);
      
      if (existing != null && existing.date != normalizedDate) {
         await DatabaseHelper.instance.deleteRecord(existing.date);
      }

      await DatabaseHelper.instance.upsertRecord(HealthRecord(
          date: normalizedDate,
          type: RecordType.weight,
          weight: existing?.weight ?? 0.0,
          bmi: existing?.bmi ?? 0.0,
          hasInjection: true,
          injectionDose: dosage,
          injectionSite: site ?? existing?.injectionSite ?? '',
          insight: existing?.insight,
          note: existing?.note
      ));
      
      return true;
    } catch (e) {
      print('❌ Add Injection Error: $e');
      return false;
    }
  }
}
