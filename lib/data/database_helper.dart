import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:flutter/material.dart';
import '../models/alarm_model.dart';
import 'dummy_alarms.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('mengjeda.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE users (
          id TEXT PRIMARY KEY,
          nama TEXT,
          email TEXT UNIQUE,
          password TEXT,
          salt TEXT
        )
      ''');
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE alarms (
        id TEXT PRIMARY KEY,
        label TEXT,
        hour INTEGER,
        minute INTEGER,
        isActive INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE medias (
        id TEXT PRIMARY KEY,
        nama TEXT,
        filePath TEXT,
        assetPath TEXT,
        isActive INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE audios (
        id TEXT PRIMARY KEY,
        nama TEXT,
        filePath TEXT,
        assetPath TEXT,
        isActive INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        nama TEXT,
        email TEXT UNIQUE,
        password TEXT,
        salt TEXT
      )
    ''');

    for (var alarm in dummyAlarms) {
      await db.insert('alarms', {
        'id': alarm.id,
        'label': alarm.label,
        'hour': alarm.time.hour,
        'minute': alarm.time.minute,
        'isActive': alarm.isActive ? 1 : 0,
      });
    }
  }

  Future<void> insertAlarm(AlarmModel alarm) async {
    final db = await instance.database;
    await db.insert('alarms', {
      'id': alarm.id,
      'label': alarm.label,
      'hour': alarm.time.hour,
      'minute': alarm.time.minute,
      'isActive': alarm.isActive ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<AlarmModel>> getAlarms() async {
    final db = await instance.database;
    final result = await db.query('alarms');
    return result.map((json) => AlarmModel(
      id: json['id'] as String,
      label: json['label'] as String,
      time: TimeOfDay(hour: json['hour'] as int, minute: json['minute'] as int),
      isActive: (json['isActive'] as int) == 1,
    )).toList();
  }

  Future<void> updateAlarm(AlarmModel alarm) async {
    final db = await instance.database;
    await db.update('alarms', {
      'label': alarm.label,
      'hour': alarm.time.hour,
      'minute': alarm.time.minute,
      'isActive': alarm.isActive ? 1 : 0,
    }, where: 'id = ?', whereArgs: [alarm.id]);
  }

  Future<void> deleteAlarm(String id) async {
    final db = await instance.database;
    await db.delete('alarms', where: 'id = ?', whereArgs: [id]);
  }
  Future<List<String>> takeLegacyJadwalIds() async {
    final db = await instance.database;
    final exists = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='jadwals'");
    if (exists.isEmpty) return [];
    final rows = await db.query('jadwals', columns: ['id']);
    await db.execute('DROP TABLE jadwals');
    return rows.map((r) => r['id'] as String).toList();
  }
}
