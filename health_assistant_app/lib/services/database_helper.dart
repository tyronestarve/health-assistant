import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:health_assistant_app/models/health_record.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('health_app.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path, 
      version: 6, 
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE health_records (
        date TEXT PRIMARY KEY,
        type TEXT,
        weight REAL,
        height REAL,
        bmi REAL,
        calories REAL,
        title TEXT,
        image_url TEXT,
        has_injection INTEGER,
        injection_dose TEXT,
        injection_site TEXT,
        note TEXT,
        analysis TEXT
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 6) {
      await db.execute('DROP TABLE IF EXISTS health_records');
      await _createDB(db, newVersion);
    }
  }

  Future<void> upsertRecord(HealthRecord record) async {
    final db = await instance.database;
    final dateStr = record.date.toIso8601String();
    
    await db.insert(
      'health_records',
      {
        'date': dateStr,
        'type': record.type.name,
        'weight': record.weight,
        'height': record.height,
        'bmi': record.bmi,
        'calories': record.calories ?? 0.0,
        'title': record.title ?? '',
        'image_url': record.imageUrl ?? '',
        'has_injection': record.hasInjection ? 1 : 0,
        'injection_dose': record.injectionDose, 
        'injection_site': record.injectionSite,
        'note': record.note ?? '',
        'analysis': record.insight ?? '', 
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertRecords(List<HealthRecord> records) async {
    final db = await instance.database;
    final batch = db.batch();
    
    for (var record in records) {
      final dateStr = record.date.toIso8601String();
      batch.insert(
        'health_records',
        {
          'date': dateStr,
          'type': record.type.name,
          'weight': record.weight,
          'height': record.height,
          'bmi': record.bmi,
          'calories': record.calories ?? 0.0,
          'title': record.title ?? '',
          'image_url': record.imageUrl ?? '',
          'has_injection': record.hasInjection ? 1 : 0,
          'injection_dose': record.injectionDose,
          'injection_site': record.injectionSite,
          'note': record.note ?? '',
          'analysis': record.insight ?? '',
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    
    await batch.commit(noResult: true);
  }

  /// Atomic Replace: Delete all of type -> Insert new
  Future<void> replaceRecords(List<HealthRecord> records, {required RecordType type}) async {
    final db = await instance.database;
    await db.transaction((txn) async {
       // 1. Delete all records of this type
       await txn.delete(
         'health_records',
         where: 'type = ?',
         whereArgs: [type.name],
       );
       
       // 2. Insert new ones
       final batch = txn.batch();
       for (var record in records) {
          final dateStr = record.date.toIso8601String();
          batch.insert(
            'health_records',
            {
              'date': dateStr,
              'type': record.type.name,
              'weight': record.weight,
              'height': record.height,
              'bmi': record.bmi,
              'calories': record.calories ?? 0.0,
              'title': record.title ?? '',
              'image_url': record.imageUrl ?? '',
              'has_injection': record.hasInjection ? 1 : 0,
              'injection_dose': record.injectionDose,
              'injection_site': record.injectionSite,
              'note': record.note ?? '',
              'analysis': record.insight ?? '',
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
       }
       await batch.commit(noResult: true);
    });
  }

  Future<List<HealthRecord>> getAllRecords() async {
    final db = await instance.database;
    
    final result = await db.query('health_records', orderBy: 'date ASC');

    return result.map((json) {
      final dateStr = json['date'] as String;
      final date = DateTime.parse(dateStr);
      final typeStr = json['type'] as String? ?? 'weight';
      
      return HealthRecord(
        date: date,
        type: typeStr == 'meal' ? RecordType.meal : RecordType.weight,
        height: (json['height'] as num?)?.toDouble() ?? 0.0,
        weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
        bmi: (json['bmi'] as num?)?.toDouble() ?? 0.0,
        calories: (json['calories'] as num?)?.toDouble(),
        title: json['title'] as String?,
        imageUrl: json['image_url'] as String?,
        hasInjection: (json['has_injection'] as int? ?? 0) == 1, 
        injectionDose: json['injection_dose'] as String? ?? '',
        injectionSite: json['injection_site'] as String? ?? '',
      )..note = json['note'] as String?
       ..insight = json['analysis'] as String?;
    }).toList();
  }

  Future<void> deleteRecord(DateTime date) async {
    final db = await instance.database;
    final dateStr = date.toIso8601String();
    
    await db.delete(
      'health_records',
      where: 'date = ?',
      whereArgs: [dateStr],
    );
  }

  Future<bool> hasRecordForDate(DateTime date) async {
    final db = await instance.database;
    final datePattern = '${date.toIso8601String().split('T')[0]}%';
    
    final result = await db.query(
      'health_records',
      where: 'date LIKE ? AND type = ?',
      whereArgs: [datePattern, 'weight'],
      limit: 1,
    );
    
    return result.isNotEmpty;
  }

  Future<HealthRecord?> getRecordByDate(DateTime date, {RecordType type = RecordType.weight}) async {
    final db = await instance.database;
    final datePattern = '${date.toIso8601String().split('T')[0]}%';
    
    final result = await db.query(
      'health_records',
      where: 'date LIKE ? AND type = ?',
      whereArgs: [datePattern, 'weight'], // Currently mostly for Weight/Injection merging
      limit: 1,
    );

    if (result.isEmpty) return null;

    final json = result.first;
    final dateStr = json['date'] as String;
    final rDate = DateTime.parse(dateStr);
    
    return HealthRecord(
      date: rDate,
      type: RecordType.weight,
      height: (json['height'] as num?)?.toDouble() ?? 0.0,
      weight: (json['weight'] as num?)?.toDouble() ?? 0.0,
      bmi: (json['bmi'] as num?)?.toDouble() ?? 0.0,
      calories: (json['calories'] as num?)?.toDouble(),
      title: json['title'] as String?,
      imageUrl: json['image_url'] as String?,
      hasInjection: (json['has_injection'] as int? ?? 0) == 1, 
      injectionDose: json['injection_dose'] as String? ?? '',
    )..note = json['note'] as String?
     ..insight = json['analysis'] as String?;
  }

  Future<void> clearAll() async {
    final db = await instance.database;
    await db.delete('health_records');
  }
}
