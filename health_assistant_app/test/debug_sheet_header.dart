import 'dart:io';
import 'package:gsheets/gsheets.dart';

Future<void> main() async {
  // 1. Read Service Account
  final file = File('assets/service_account.json');
  if (!await file.exists()) {
    print('❌ service_account.json not found at ${file.absolute.path}');
    return;
  }
  final creds = await file.readAsString();
  
  // 2. Init GSheets
  final gsheets = GSheets(creds);
  const spreadsheetId = '129RDhkQ-OMfADHY9uoShNsPmJ4XJrWn_f4UstRc8eRQ';
  
  try {
    final ss = await gsheets.spreadsheet(spreadsheetId);
    final sheet = ss.worksheetByTitle('工作表1');
    
    if (sheet == null) {
      print('❌ Sheet "工作表1" not found');
      return;
    }
    
    // 3. Fetch Header and First Data Rows
    // Assuming Headers are somewhere in top 5 rows
    final rows = await sheet.values.allRows(fromRow: 1, count: 30);
    
    print('📊 Sheet Data Dump (First 30 Rows):');
    for (var i = 0; i < rows.length; i++) {
      print('Row ${i + 1}: ${rows[i]}');
    }
    
  } catch (e) {
    print('❌ Error: $e');
  }
}
