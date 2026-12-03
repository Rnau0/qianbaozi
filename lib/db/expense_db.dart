import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/expense.dart';

/// 第一层本地存储：SQLite（sqflite）。
/// 对应课程 Web 的 localStorage，但比它更适合结构化数据：可按分类、时间查询，
/// 可排序、可去重。表结构见 _createDb。
class ExpenseDb {
  static const String _dbName = 'qianbaozi.db';
  static const int _dbVersion = 1;
  static Database? _db;

  static Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, _dbName),
      version: _dbVersion,
      onCreate: _createDb,
    );
    return _db!;
  }

  static Future<void> _createDb(Database db, int version) async {
    await db.execute('''
      CREATE TABLE expenses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        merchant TEXT NOT NULL,
        date INTEGER NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        source TEXT NOT NULL DEFAULT 'manual',
        confirmed INTEGER NOT NULL DEFAULT 1,
        dedupKey TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX idx_expenses_dedup ON expenses(dedupKey)',
    );
    await db.execute('CREATE INDEX idx_expenses_date ON expenses(date)');
    await db.execute('''
      CREATE TABLE ai_reports(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        month TEXT NOT NULL,
        summary TEXT NOT NULL,
        tips TEXT NOT NULL,
        createdAt INTEGER NOT NULL,
        isAiGenerated INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('CREATE INDEX idx_reports_month ON ai_reports(month)');
  }

  static Future<int> insert(Expense e) async {
    final db = await database;
    final map = e.toJson()..remove('id');
    map['dedupKey'] = e.dedupKey;
    return db.insert(
      'expenses',
      map,
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// 返回 true = 新入库；false = 已存在（按 dedupKey 去重，导入时用）。
  static Future<bool> insertIfNew(Expense e) async {
    final id = await insert(e);
    return id != 0;
  }

  static Future<int> update(Expense e) async {
    final db = await database;
    final map = e.toJson()..remove('id');
    map['dedupKey'] = e.dedupKey;
    return db.update('expenses', map, where: 'id = ?', whereArgs: [e.id]);
  }

  static Future<int> delete(int id) async {
    final db = await database;
    return db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Expense>> all() async {
    final db = await database;
    final rows = await db.query('expenses', orderBy: 'date DESC');
    return rows.map(_fromRow).toList();
  }

  static Future<List<Expense>> byMonth(int year, int month) async {
    final start = DateTime(year, month, 1).millisecondsSinceEpoch;
    final end = DateTime(year, month + 1, 1).millisecondsSinceEpoch;
    final db = await database;
    final rows = await db.query(
      'expenses',
      where: 'date >= ? AND date < ?',
      whereArgs: [start, end],
      orderBy: 'date DESC',
    );
    return rows.map(_fromRow).toList();
  }

  static Future<List<Expense>> pending() async {
    final db = await database;
    final rows = await db.query(
      'expenses',
      where: 'confirmed = 0',
      orderBy: 'date DESC',
    );
    return rows.map(_fromRow).toList();
  }

  static Future<int> deleteAll() async {
    final db = await database;
    return db.delete('expenses');
  }

  static Expense _fromRow(Map<String, dynamic> row) {
    return Expense.fromJson({
      'id': row['id'],
      'amount': row['amount'],
      'category': row['category'],
      'merchant': row['merchant'],
      'date': row['date'],
      'note': row['note'],
      'source': row['source'],
      'confirmed': (row['confirmed'] as int) == 1,
    });
  }

  // ---- AI 月报 ----
  static Future<int> saveReport(AiReport r) async {
    final db = await database;
    final map = r.toJson()..remove('id');
    return db.insert('ai_reports', map);
  }

  static Future<List<AiReport>> reports() async {
    final db = await database;
    final rows = await db.query('ai_reports', orderBy: 'createdAt DESC');
    return rows.map(AiReport.fromMap).toList();
  }

  static Future<AiReport?> latestReportForMonth(String month) async {
    final db = await database;
    final rows = await db.query(
      'ai_reports',
      where: 'month = ?',
      whereArgs: [month],
      orderBy: 'createdAt DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AiReport.fromMap(rows.first);
  }
}
