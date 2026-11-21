import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/entrance_exam_models.dart';
import '../models/question_model.dart';

/// Local SQLite (sqflite) persistence layer for Grade 12 Entrance Exam Mode.
/// Uses real sqflite on Android/iOS and safely falls back to SharedPreferences on Web.
class EntranceExamDb {
  static const String _dbName = 'ecc_entrance_exam_12.db';
  static const int _dbVersion = 1;
  static const String _tableQuestions = 'entrance_exam_questions';
  static const String _tableDownloads = 'entrance_exam_downloads';
  static const String _tableResults = 'entrance_exam_results';

  static Database? _db;

  static Future<Database?> _getDatabase() async {
    if (kIsWeb) return null;
    if (_db != null) return _db;

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS $_tableQuestions (
            id TEXT PRIMARY KEY,
            subject TEXT NOT NULL,
            stream TEXT NOT NULL,
            question_number INTEGER NOT NULL,
            order_index INTEGER NOT NULL,
            question_text TEXT NOT NULL,
            options_json TEXT NOT NULL,
            explanation TEXT,
            question_image_url TEXT,
            year TEXT,
            topic TEXT,
            difficulty TEXT,
            time_limit_seconds INTEGER NOT NULL DEFAULT 60,
            downloaded_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE INDEX IF NOT EXISTS idx_ee_q_subject
          ON $_tableQuestions (subject, question_number)
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS $_tableDownloads (
            subject TEXT PRIMARY KEY,
            stream TEXT NOT NULL,
            question_count INTEGER NOT NULL DEFAULT 0,
            downloaded_at INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE IF NOT EXISTS $_tableResults (
            subject TEXT PRIMARY KEY,
            stream TEXT NOT NULL,
            best_score_percent INTEGER NOT NULL DEFAULT 0,
            correct_count INTEGER NOT NULL DEFAULT 0,
            total_questions INTEGER NOT NULL DEFAULT 0,
            time_spent_seconds INTEGER NOT NULL DEFAULT 0,
            submitted_at TEXT NOT NULL,
            is_synced INTEGER NOT NULL DEFAULT 0
          )
        ''');
      },
    );

    return _db;
  }

  /// Saves downloaded Grade 12 subject questions to sqflite for offline practice.
  static Future<void> saveSubjectQuestions({
    required String subject,
    required String stream,
    required List<QuestionModel> questions,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final encoded = questions.map((q) => jsonEncode(q.toJson())).toList();
      await prefs.setStringList('web_ee_questions_${subject.toLowerCase()}', encoded);
      await prefs.setString(
        'web_ee_meta_${subject.toLowerCase()}',
        jsonEncode({
          'subject': subject,
          'stream': stream,
          'question_count': questions.length,
          'downloaded_at': nowMs,
        }),
      );
      return;
    }

    final db = await _getDatabase();
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete(
        _tableQuestions,
        where: 'LOWER(subject) = ?',
        whereArgs: [subject.toLowerCase()],
      );

      for (final q in questions) {
        await txn.insert(
          _tableQuestions,
          {
            'id': q.id,
            'subject': subject,
            'stream': stream,
            'question_number': q.questionNumber,
            'order_index': q.orderIndex,
            'question_text': q.questionText,
            'options_json': jsonEncode(q.options.map((o) => o.toJson()).toList()),
            'explanation': q.explanation,
            'question_image_url': q.questionImageUrl,
            'year': q.year,
            'topic': q.topic,
            'difficulty': q.difficulty ?? 'medium',
            'time_limit_seconds': q.timeLimitSeconds,
            'downloaded_at': nowMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      await txn.insert(
        _tableDownloads,
        {
          'subject': subject,
          'stream': stream,
          'question_count': questions.length,
          'downloaded_at': nowMs,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  /// Loads offline subject questions from sqflite.
  static Future<List<QuestionModel>> getOfflineSubjectQuestions(String subject) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList('web_ee_questions_${subject.toLowerCase()}') ?? [];
      return raw
          .map((s) => QuestionModel.fromJson(jsonDecode(s) as Map<String, dynamic>))
          .toList();
    }

    final db = await _getDatabase();
    if (db == null) return [];

    final rows = await db.query(
      _tableQuestions,
      where: 'LOWER(subject) = ?',
      whereArgs: [subject.toLowerCase()],
      orderBy: 'order_index ASC, question_number ASC',
    );

    return rows.map((row) {
      List<QuestionOption> opts = [];
      try {
        final decoded = jsonDecode(row['options_json']?.toString() ?? '[]');
        if (decoded is List) {
          opts = decoded
              .map((o) => QuestionOption.fromJson(Map<String, dynamic>.from(o as Map)))
              .toList();
        }
      } catch (_) {}

      return QuestionModel(
        id: row['id']?.toString() ?? '',
        grade: 12,
        subject: row['subject']?.toString() ?? subject,
        questionNumber: (row['question_number'] as num?)?.toInt() ?? 1,
        orderIndex: (row['order_index'] as num?)?.toInt() ?? 1,
        questionText: row['question_text']?.toString() ?? '',
        options: opts,
        explanation: row['explanation']?.toString(),
        questionImageUrl: row['question_image_url']?.toString(),
        year: row['year']?.toString(),
        topic: row['topic']?.toString(),
        difficulty: row['difficulty']?.toString() ?? 'medium',
        timeLimitSeconds: (row['time_limit_seconds'] as num?)?.toInt() ?? 60,
        examCategory: 'entrance_12',
      );
    }).toList();
  }

  /// Removes offline cached questions for a subject.
  static Future<void> deleteOfflineSubject(String subject) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('web_ee_questions_${subject.toLowerCase()}');
      await prefs.remove('web_ee_meta_${subject.toLowerCase()}');
      return;
    }

    final db = await _getDatabase();
    if (db == null) return;

    await db.transaction((txn) async {
      await txn.delete(
        _tableQuestions,
        where: 'LOWER(subject) = ?',
        whereArgs: [subject.toLowerCase()],
      );
      await txn.delete(
        _tableDownloads,
        where: 'LOWER(subject) = ?',
        whereArgs: [subject.toLowerCase()],
      );
    });
  }

  /// Records the student's local result (with pending sync status if offline).
  static Future<void> saveLocalResult(EntranceExamSubmission submission) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final key = 'web_ee_result_${submission.subject.toLowerCase()}';
      final existingRaw = prefs.getString(key);
      int bestScore = submission.scorePercent;
      int bestTime = submission.timeSpentSeconds;
      int bestCorrect = submission.correctCount;

      if (existingRaw != null) {
        try {
          final existing = jsonDecode(existingRaw) as Map<String, dynamic>;
          final prevScore = (existing['score_percent'] as num?)?.toInt() ?? 0;
          final prevTime = (existing['time_spent_seconds'] as num?)?.toInt() ?? 0;
          if (prevScore > bestScore || (prevScore == bestScore && prevTime > 0 && prevTime < bestTime)) {
            bestScore = prevScore;
            bestTime = prevTime;
            bestCorrect = (existing['correct_count'] as num?)?.toInt() ?? bestCorrect;
          }
        } catch (_) {}
      }

      await prefs.setString(
        key,
        jsonEncode({
          'subject': submission.subject,
          'stream': submission.stream,
          'score_percent': bestScore,
          'correct_count': bestCorrect,
          'total_questions': submission.totalQuestions,
          'time_spent_seconds': bestTime,
          'submitted_at': submission.submittedAt.toIso8601String(),
          'is_synced': submission.isSynced,
        }),
      );
      return;
    }

    final db = await _getDatabase();
    if (db == null) return;

    final existing = await db.query(
      _tableResults,
      where: 'LOWER(subject) = ?',
      whereArgs: [submission.subject.toLowerCase()],
      limit: 1,
    );

    int bestScore = submission.scorePercent;
    int bestTime = submission.timeSpentSeconds;
    int bestCorrect = submission.correctCount;
    int bestTotal = submission.totalQuestions;

    if (existing.isNotEmpty) {
      final prevScore = (existing.first['best_score_percent'] as num?)?.toInt() ?? 0;
      final prevTime = (existing.first['time_spent_seconds'] as num?)?.toInt() ?? 0;
      if (prevScore > bestScore ||
          (prevScore == bestScore && prevTime > 0 && prevTime < bestTime)) {
        bestScore = prevScore;
        bestTime = prevTime;
        bestCorrect = (existing.first['correct_count'] as num?)?.toInt() ?? bestCorrect;
        bestTotal = (existing.first['total_questions'] as num?)?.toInt() ?? bestTotal;
      }
    }

    await db.insert(
      _tableResults,
      {
        'subject': submission.subject,
        'stream': submission.stream,
        'best_score_percent': bestScore,
        'correct_count': bestCorrect,
        'total_questions': bestTotal,
        'time_spent_seconds': bestTime,
        'submitted_at': submission.submittedAt.toIso8601String(),
        'is_synced': submission.isSynced ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Marks a subject's pending local score as synced online.
  static Future<void> markResultSynced(String subject) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final key = 'web_ee_result_${subject.toLowerCase()}';
      final raw = prefs.getString(key);
      if (raw != null) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded['is_synced'] = true;
        await prefs.setString(key, jsonEncode(decoded));
      }
      return;
    }

    final db = await _getDatabase();
    if (db == null) return;

    await db.update(
      _tableResults,
      {'is_synced': 1},
      where: 'LOWER(subject) = ?',
      whereArgs: [subject.toLowerCase()],
    );
  }

  /// Returns any pending unsynced submissions so they can be synced once online.
  static Future<List<EntranceExamSubmission>> getPendingSyncSubmissions() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      final List<EntranceExamSubmission> pending = [];
      for (final meta in EntranceSubjectMeta.allUniqueSubjects) {
        final raw = prefs.getString('web_ee_result_${meta.name.toLowerCase()}');
        if (raw != null) {
          try {
            final map = jsonDecode(raw) as Map<String, dynamic>;
            if (map['is_synced'] != true && map['is_synced'] != 1) {
              pending.add(EntranceExamSubmission.fromMap(map));
            }
          } catch (_) {}
        }
      }
      return pending;
    }

    final db = await _getDatabase();
    if (db == null) return [];

    final rows = await db.query(
      _tableResults,
      where: 'is_synced = ?',
      whereArgs: [0],
    );

    return rows
        .map((r) => EntranceExamSubmission(
              subject: r['subject']?.toString() ?? '',
              stream: r['stream']?.toString() ?? 'Natural',
              scorePercent: (r['best_score_percent'] as num?)?.toInt() ?? 0,
              correctCount: (r['correct_count'] as num?)?.toInt() ?? 0,
              totalQuestions: (r['total_questions'] as num?)?.toInt() ?? 0,
              timeSpentSeconds: (r['time_spent_seconds'] as num?)?.toInt() ?? 0,
              submittedAt:
                  DateTime.tryParse(r['submitted_at']?.toString() ?? '') ??
                      DateTime.now(),
              isSynced: false,
            ))
        .toList();
  }

  /// Fetches offline download + local score status for every subject in a stream.
  static Future<Map<String, OfflineExamSubjectStatus>> getStreamStatuses(
    EntranceStream stream,
  ) async {
    final subjects = EntranceSubjectMeta.subjectsForStream(stream);
    final Map<String, OfflineExamSubjectStatus> result = {};

    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      for (final sub in subjects) {
        int qCount = 0;
        DateTime? dlAt;
        int? bestScore;
        bool hasPending = false;

        final metaRaw = prefs.getString('web_ee_meta_${sub.name.toLowerCase()}');
        if (metaRaw != null) {
          try {
            final meta = jsonDecode(metaRaw) as Map<String, dynamic>;
            qCount = (meta['question_count'] as num?)?.toInt() ?? 0;
            final ms = (meta['downloaded_at'] as num?)?.toInt();
            if (ms != null) dlAt = DateTime.fromMillisecondsSinceEpoch(ms);
          } catch (_) {}
        }

        final resRaw = prefs.getString('web_ee_result_${sub.name.toLowerCase()}');
        if (resRaw != null) {
          try {
            final res = jsonDecode(resRaw) as Map<String, dynamic>;
            bestScore = (res['score_percent'] as num?)?.toInt();
            hasPending = res['is_synced'] != true && res['is_synced'] != 1;
          } catch (_) {}
        }

        result[sub.name] = OfflineExamSubjectStatus(
          subject: sub.name,
          stream: stream.key,
          questionCount: qCount,
          downloadedAt: dlAt,
          bestLocalScore: bestScore,
          hasPendingSync: hasPending,
        );
      }
      return result;
    }

    final db = await _getDatabase();
    if (db == null) {
      for (final sub in subjects) {
        result[sub.name] = OfflineExamSubjectStatus(
          subject: sub.name,
          stream: stream.key,
        );
      }
      return result;
    }

    final downloadRows = await db.query(_tableDownloads);
    final resultRows = await db.query(_tableResults);

    final dlBySubject = {
      for (final r in downloadRows)
        (r['subject']?.toString() ?? '').toLowerCase(): r
    };
    final resBySubject = {
      for (final r in resultRows)
        (r['subject']?.toString() ?? '').toLowerCase(): r
    };

    for (final sub in subjects) {
      final key = sub.name.toLowerCase();
      final dl = dlBySubject[key];
      final res = resBySubject[key];

      final dlMs = (dl?['downloaded_at'] as num?)?.toInt();
      result[sub.name] = OfflineExamSubjectStatus(
        subject: sub.name,
        stream: stream.key,
        questionCount: (dl?['question_count'] as num?)?.toInt() ?? 0,
        downloadedAt: dlMs != null ? DateTime.fromMillisecondsSinceEpoch(dlMs) : null,
        bestLocalScore: (res?['best_score_percent'] as num?)?.toInt(),
        hasPendingSync: res != null && (res['is_synced'] == 0),
      );
    }

    return result;
  }
}
