// ignore_for_file: avoid_print

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // Get database instance
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('recordings.db');
    return _database!;
  }

  // Initialize database
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }
  

  // Create table
  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE recordings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        filename TEXT NOT NULL,
        filepath TEXT NOT NULL,
        transcription TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    print('✅ Database table created');
  }

  // Insert a recording
  Future<int> insertRecording({
    required String filename,
    required String filepath,
    String? transcription,
    required String createdAt,
  }) async {
    final db = await instance.database;
    
    final data = {
      'filename': filename,
      'filepath': filepath,
      'transcription': transcription,
      'created_at': createdAt,
    };
    
    final id = await db.insert('recordings', data);
    print('✅ Recording saved to database with ID: $id');
    return id;
  }

  // Get all recordings
  Future<List<Map<String, dynamic>>> getAllRecordings() async {
    final db = await instance.database;
    return await db.query('recordings', orderBy: 'created_at DESC');
  }

  // Update transcription for a recording
  Future<int> updateTranscription(String filepath, String transcription) async {
    final db = await instance.database;
    
    return await db.update(
      'recordings',
      {'transcription': transcription},
      where: 'filepath = ?',
      whereArgs: [filepath],
    );
  }

  // Delete a recording
  Future<int> deleteRecording(String filepath) async {
    final db = await instance.database;
    
    final result = await db.delete(
      'recordings',
      where: 'filepath = ?',
      whereArgs: [filepath],
    );
    
    print('✅ Recording deleted from database');
    return result;
  }

  // Get recording by filepath
  Future<Map<String, dynamic>?> getRecordingByPath(String filepath) async {
    final db = await instance.database;
    
    final results = await db.query(
      'recordings',
      where: 'filepath = ?',
      whereArgs: [filepath],
    );
    
    if (results.isNotEmpty) {
      return results.first;
    }
    return null;
  }

  // Close database
  Future close() async {
    final db = await instance.database;
    db.close();
  }
}