import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const String syllabusAssetPath = 'assets/puc1_syllabus.json';
  static const int _dbVersion = 2;

  Database? _db;

  Future<Database> get database async => _db ??= await _initDb();

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'puc1_planner.db');
    return openDatabase(
      path,
      version: _dbVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE chapters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL,
        name TEXT NOT NULL,
        valuation_marks INTEGER NOT NULL,
        est_hours REAL NOT NULL,
        completed_hours REAL NOT NULL DEFAULT 0,
        mastery_pct REAL NOT NULL DEFAULT 0,
        content TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute('''
      CREATE TABLE questions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        chapter_id INTEGER NOT NULL,
        question_tex TEXT NOT NULL,
        opt_a TEXT NOT NULL,
        opt_b TEXT NOT NULL,
        opt_c TEXT NOT NULL,
        opt_d TEXT NOT NULL,
        correct_idx INTEGER NOT NULL,
        explanation_tex TEXT NOT NULL,
        marks INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (chapter_id) REFERENCES chapters(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE exam_attempts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        date TEXT NOT NULL,
        score REAL NOT NULL,
        total_marks REAL NOT NULL,
        chapter_breakdown_json TEXT NOT NULL
      )
    ''');

    await _seedData(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final cols = await db.rawQuery('PRAGMA table_info(chapters)');
      final hasContent = cols.any((c) => c['name'] == 'content');
      if (!hasContent) {
        await db.execute(
          "ALTER TABLE chapters ADD COLUMN content TEXT NOT NULL DEFAULT ''",
        );
      }
      await _seedData(db);
    }
  }

  Future<void> _seedData(Database db) async {
    final jsonStr = await rootBundle.loadString(syllabusAssetPath);
    await _insertJsonIntoDb(db, jsonStr);
  }

  Future<int> reloadDefaultSyllabus() async {
    final db = await database;
    final jsonStr = await rootBundle.loadString(syllabusAssetPath);
    return _insertJsonIntoDb(db, jsonStr);
  }

  Future<int> importSyllabusJson(String jsonStr) async {
    final db = await database;
    return _insertJsonIntoDb(db, jsonStr);
  }

  Future<int> _insertJsonIntoDb(DatabaseExecutor db, String jsonStr) async {
    final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
    final chaptersList = decoded['chapters'] as List<dynamic>? ?? [];
    var importedChapters = 0;

    Future<void> runInsert(DatabaseExecutor exec) async {
      for (final rawChapter in chaptersList) {
        final c = rawChapter as Map<String, dynamic>;
        final subject = normalizeSubject(c['subject'] as String);
        final name = (c['name'] as String).trim();
        final content = (c['content'] as String?) ?? '';
        final valuationMarks = (c['valuation_marks'] as num).toInt();
        final estHours = (c['est_hours'] as num).toDouble();

        final existing = await exec.query(
          'chapters',
          columns: ['id', 'content'],
          where: 'subject = ? AND name = ?',
          whereArgs: [subject, name],
          limit: 1,
        );

        int chapterId;
        if (existing.isNotEmpty) {
          chapterId = existing.first['id'] as int;
          await exec.update(
            'chapters',
            {
              'valuation_marks': valuationMarks,
              'est_hours': estHours,
              if (content.isNotEmpty) 'content': content,
            },
            where: 'id = ?',
            whereArgs: [chapterId],
          );
        } else {
          chapterId = await exec.insert('chapters', {
            'subject': subject,
            'name': name,
            'valuation_marks': valuationMarks,
            'est_hours': estHours,
            'completed_hours': (c['completed_hours'] as num?)?.toDouble() ?? 0.0,
            'mastery_pct': (c['mastery_pct'] as num?)?.toDouble() ?? 0.0,
            'content': content,
          });
        }
        importedChapters++;

        final existingQuestions = await exec.query(
          'questions',
          columns: ['question_tex'],
          where: 'chapter_id = ?',
          whereArgs: [chapterId],
        );
        final existingTexSet = existingQuestions
            .map((row) => (row['question_tex'] as String).trim())
            .toSet();

        final questionsList = c['questions'] as List<dynamic>? ?? [];
        for (final rawQuestion in questionsList) {
          final q = rawQuestion as Map<String, dynamic>;
          final qTex = (q['question_tex'] as String).trim();
          if (existingTexSet.contains(qTex)) continue;
          await exec.insert('questions', {
            'chapter_id': chapterId,
            'question_tex': qTex,
            'opt_a': q['opt_a'] as String,
            'opt_b': q['opt_b'] as String,
            'opt_c': q['opt_c'] as String,
            'opt_d': q['opt_d'] as String,
            'correct_idx': (q['correct_idx'] as num).toInt(),
            'explanation_tex': q['explanation_tex'] as String,
            'marks': (q['marks'] as num?)?.toInt() ?? 1,
          });
          existingTexSet.add(qTex);
        }
      }
    }

    if (db is Database) {
      await db.transaction((txn) => runInsert(txn));
    } else {
      await runInsert(db);
    }

    return importedChapters;
  }

  Future<List<Chapter>> getChapters({String? subject}) async {
    final db = await database;
    final rows = await db.query(
      'chapters',
      where: subject != null ? 'subject = ?' : null,
      whereArgs: subject != null ? [normalizeSubject(subject)] : null,
      orderBy: 'id ASC',
    );
    return rows.map(Chapter.fromMap).toList();
  }

  Future<int> insertChapter(Chapter chapter) async {
    final db = await database;
    return db.insert('chapters', chapter.toMap());
  }

  Future<int> updateChapter(Chapter chapter) async {
    final db = await database;
    return db.update(
      'chapters',
      chapter.toMap(),
      where: 'id = ?',
      whereArgs: [chapter.id],
    );
  }

  Future<int> deleteChapter(int id) async {
    final db = await database;
    return db.delete('chapters', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Question>> getQuestions({int? chapterId}) async {
    final db = await database;
    final rows = await db.query(
      'questions',
      where: chapterId != null ? 'chapter_id = ?' : null,
      whereArgs: chapterId != null ? [chapterId] : null,
      orderBy: 'id ASC',
    );
    return rows.map(Question.fromMap).toList();
  }

  Future<int> insertQuestion(Question question) async {
    final db = await database;
    return db.insert('questions', question.toMap());
  }

  Future<List<ExamAttempt>> getExamAttempts() async {
    final db = await database;
    final rows = await db.query('exam_attempts', orderBy: 'id DESC');
    return rows.map(ExamAttempt.fromMap).toList();
  }

  Future<int> insertExamAttempt(ExamAttempt attempt) async {
    final db = await database;
    return db.insert('exam_attempts', attempt.toMap());
  }
}
