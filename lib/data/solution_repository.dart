import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../core/storyboard/sample_storyboards.dart';
import '../core/storyboard/storyboard_models.dart';
import '../core/storyboard/storyboard_parser.dart';
import 'local_database.dart';

class SolutionRecord {
  const SolutionRecord({
    required this.id,
    required this.title,
    required this.topic,
    required this.problemText,
    required this.storyboardJson,
    required this.isBookmarked,
    required this.isDemo,
    required this.createdAt,
  });

  final String id;
  final String title;
  final MathTopic topic;
  final String problemText;
  final String storyboardJson;
  final bool isBookmarked;
  final bool isDemo;
  final DateTime createdAt;

  SigmathStoryboard get storyboard =>
      StoryboardParser.parse(storyboardJson).storyboard;

  factory SolutionRecord.fromRow(Map<String, Object?> row) {
    return SolutionRecord(
      id: row['id'] as String,
      title: row['title'] as String,
      topic: MathTopic.fromString(row['topic'] as String?),
      problemText: row['problem_text'] as String,
      storyboardJson: row['storyboard_json'] as String,
      isBookmarked: (row['is_bookmarked'] as int? ?? 0) == 1,
      isDemo: (row['is_demo'] as int? ?? 0) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        row['created_at'] as int? ?? 0,
      ),
    );
  }
}

class ExportedVideoRecord {
  const ExportedVideoRecord({
    required this.id,
    required this.solutionId,
    required this.title,
    required this.filePath,
    required this.resolution,
    required this.durationSec,
    required this.fileSizeBytes,
    required this.createdAt,
  });

  final String id;
  final String solutionId;
  final String title;
  final String filePath;
  final String resolution;
  final double durationSec;
  final int fileSizeBytes;
  final DateTime createdAt;

  factory ExportedVideoRecord.fromRow(Map<String, Object?> row) {
    return ExportedVideoRecord(
      id: row['id'] as String,
      solutionId: row['solution_id'] as String,
      title: row['title'] as String,
      filePath: row['file_path'] as String,
      resolution: row['resolution'] as String,
      durationSec: (row['duration_sec'] as num?)?.toDouble() ?? 0,
      fileSizeBytes: row['file_size_bytes'] as int? ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        row['created_at'] as int? ?? 0,
      ),
    );
  }
}

class SolutionRepository extends ChangeNotifier {
  SolutionRepository({
    LocalDatabase? db,
    this._prefs,
  }) : _db = db ?? LocalDatabase.instance,
       _inMemory = false;

  SolutionRepository.inMemory({List<SolutionRecord>? seed})
    : _db = LocalDatabase.instance,
      _prefs = null,
      _inMemory = true {
    if (seed != null) {
      _solutions = List<SolutionRecord>.from(seed);
    } else {
      final now = DateTime.now();
      _solutions = [
        for (var i = 0; i < SampleStoryboards.all.length; i++)
          SolutionRecord(
            id: SampleStoryboards.all[i].id,
            title: SampleStoryboards.all[i].storyboard.title,
            topic: SampleStoryboards.all[i].storyboard.topic,
            problemText: SampleStoryboards.all[i].problemText,
            storyboardJson: jsonEncode(
              SampleStoryboards.all[i].storyboard.toJson(),
            ),
            isBookmarked: i == 0,
            isDemo: true,
            createdAt: now.subtract(Duration(minutes: i * 15)),
          ),
      ];
    }
    _initialized = true;
  }

  static const _seededKey = 'sigmath_seeded_v1';

  final LocalDatabase _db;
  final SharedPreferences? _prefs;
  final bool _inMemory;

  List<SolutionRecord> _solutions = [];
  List<ExportedVideoRecord> _videos = [];
  bool _initialized = false;

  List<SolutionRecord> get allSolutions => List.unmodifiable(_solutions);
  List<SolutionRecord> get bookmarkedSolutions =>
      _solutions.where((s) => s.isBookmarked).toList(growable: false);
  List<ExportedVideoRecord> get exportedVideos => List.unmodifiable(_videos);
  bool get isInitialized => _initialized;

  int get solvedThisWeekCount {
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    return _solutions.where((s) => s.createdAt.isAfter(weekAgo)).length;
  }

  Map<MathTopic, int> get countsByTopic {
    final map = {for (final t in MathTopic.values) t: 0};
    for (final s in _solutions) {
      map[s.topic] = (map[s.topic] ?? 0) + 1;
    }
    return map;
  }

  Future<void> initialize() async {
    if (_initialized || _inMemory) return;
    await _seedDemoDataIfNeeded();
    await refresh();
    _initialized = true;
    notifyListeners();
  }

  Future<void> _seedDemoDataIfNeeded() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    if (prefs.getBool(_seededKey) == true) return;

    final db = await _db.database;
    final now = DateTime.now();
    final batch = db.batch();
    for (var i = 0; i < SampleStoryboards.all.length; i++) {
      final entry = SampleStoryboards.all[i];
      batch.insert(
        'solutions',
        {
          'id': entry.id,
          'title': entry.storyboard.title,
          'topic': entry.storyboard.topic.name,
          'problem_text': entry.problemText,
          'storyboard_json': jsonEncode(entry.storyboard.toJson()),
          'is_bookmarked': i == 0 ? 1 : 0,
          'is_demo': 1,
          'created_at':
              now.subtract(Duration(minutes: i * 15)).millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
    await prefs.setBool(_seededKey, true);
  }

  Future<void> refresh() async {
    if (_inMemory) {
      notifyListeners();
      return;
    }
    final db = await _db.database;
    final solRows = await db.query(
      'solutions',
      orderBy: 'created_at DESC',
    );
    final vidRows = await db.query(
      'exported_videos',
      orderBy: 'created_at DESC',
    );
    _solutions = solRows.map(SolutionRecord.fromRow).toList();
    _videos = vidRows.map(ExportedVideoRecord.fromRow).toList();
    notifyListeners();
  }

  Future<SolutionRecord> saveStoryboard({
    required SigmathStoryboard storyboard,
    required String problemText,
    bool bookmarked = false,
  }) async {
    final id = 'sol_${DateTime.now().millisecondsSinceEpoch}';
    final now = DateTime.now();
    final record = SolutionRecord(
      id: id,
      title: storyboard.title,
      topic: storyboard.topic,
      problemText: problemText.trim().isEmpty
          ? storyboard.title
          : problemText.trim(),
      storyboardJson: jsonEncode(storyboard.toJson()),
      isBookmarked: bookmarked,
      isDemo: false,
      createdAt: now,
    );
    if (_inMemory) {
      _solutions.insert(0, record);
      notifyListeners();
      return record;
    }
    final db = await _db.database;
    final row = {
      'id': record.id,
      'title': record.title,
      'topic': record.topic.name,
      'problem_text': record.problemText,
      'storyboard_json': record.storyboardJson,
      'is_bookmarked': record.isBookmarked ? 1 : 0,
      'is_demo': 0,
      'created_at': now.millisecondsSinceEpoch,
    };
    await db.insert('solutions', row);
    await refresh();
    return record;
  }

  Future<void> toggleBookmark(String id) async {
    final idx = _solutions.indexWhere((s) => s.id == id);
    if (idx < 0) return;
    final next = !_solutions[idx].isBookmarked;
    if (_inMemory) {
      final cur = _solutions[idx];
      _solutions[idx] = SolutionRecord(
        id: cur.id,
        title: cur.title,
        topic: cur.topic,
        problemText: cur.problemText,
        storyboardJson: cur.storyboardJson,
        isBookmarked: next,
        isDemo: cur.isDemo,
        createdAt: cur.createdAt,
      );
      notifyListeners();
      return;
    }
    final db = await _db.database;
    await db.update(
      'solutions',
      {'is_bookmarked': next ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    await refresh();
  }

  Future<void> deleteSolution(String id) async {
    if (_inMemory) {
      _solutions.removeWhere((s) => s.id == id);
      notifyListeners();
      return;
    }
    final db = await _db.database;
    await db.delete('solutions', where: 'id = ?', whereArgs: [id]);
    await refresh();
  }

  List<SolutionRecord> byTopic(MathTopic topic) {
    return _solutions.where((s) => s.topic == topic).toList(growable: false);
  }

  Future<void> saveExportedVideo(ExportedVideoRecord record) async {
    if (_inMemory) {
      _videos.insert(0, record);
      notifyListeners();
      return;
    }
    final db = await _db.database;
    await db.insert(
      'exported_videos',
      {
        'id': record.id,
        'solution_id': record.solutionId,
        'title': record.title,
        'file_path': record.filePath,
        'resolution': record.resolution,
        'duration_sec': record.durationSec,
        'file_size_bytes': record.fileSizeBytes,
        'created_at': record.createdAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await refresh();
  }

  Future<void> deleteExportedVideo(String id) async {
    final idx = _videos.indexWhere((v) => v.id == id);
    if (idx >= 0 && !_inMemory) {
      try {
        final f = File(_videos[idx].filePath);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    if (_inMemory) {
      _videos.removeWhere((v) => v.id == id);
      notifyListeners();
      return;
    }
    final db = await _db.database;
    await db.delete('exported_videos', where: 'id = ?', whereArgs: [id]);
    await refresh();
  }
}
