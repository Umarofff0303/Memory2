import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/study_models.dart';
import 'study_repository.dart';

class LocalDatabase implements StudyRepository {
  Database? _database;
  Future<Database>? _opening;
  int _lastGeneratedId = 0;

  int _nextUniqueMicroId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    _lastGeneratedId = now > _lastGeneratedId ? now : _lastGeneratedId + 1;
    return _lastGeneratedId;
  }

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) return existing;
    return _opening ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    try {
      final root = await getDatabasesPath();
      final db = await openDatabase(
        p.join(root, 'study_space.db'),
        version: 2,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE study_sets (
            id INTEGER PRIMARY KEY,
            title TEXT NOT NULL,
            folderId INTEGER,
            updatedAt INTEGER NOT NULL
          )
        ''');
          await db.execute('''
          CREATE TABLE study_cards (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            setId INTEGER NOT NULL,
            term TEXT NOT NULL,
            definition TEXT NOT NULL,
            position INTEGER NOT NULL,
            FOREIGN KEY(setId) REFERENCES study_sets(id) ON DELETE CASCADE
          )
        ''');
          await db.execute('''
          CREATE TABLE study_folders (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL
          )
        ''');
          await db.execute('''
          CREATE TABLE study_progress (
            setId INTEGER PRIMARY KEY,
            reviewedIds TEXT NOT NULL,
            knownIds TEXT NOT NULL,
            updatedAt INTEGER NOT NULL
          )
        ''');
          await db.execute('''
          CREATE TABLE local_groups (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            createdAt INTEGER NOT NULL
          )
        ''');
          await _createAiTables(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) await _createAiTables(db);
        },
      );
      _database = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  @override
  Future<List<StudySet>> getSets() async {
    final db = await database;
    final rows = await db.query('study_sets', orderBy: 'updatedAt DESC');
    final result = <StudySet>[];
    for (final row in rows) {
      final id = row['id'] as int;
      final cardRows = await db.query(
        'study_cards',
        where: 'setId = ?',
        whereArgs: <Object>[id],
        orderBy: 'position ASC',
      );
      result.add(StudySet(
        id: id,
        title: row['title'] as String,
        folderId: row['folderId'] as int?,
        updatedAt: row['updatedAt'] as int,
        cards: cardRows
            .map((card) => StudyCard(
                  id: card['id'] as int,
                  term: card['term'] as String,
                  definition: card['definition'] as String,
                ))
            .toList(),
      ));
    }
    return result;
  }

  @override
  Future<StudySet> saveSet(StudySet set) async {
    final db = await database;
    final setId = set.id ?? _nextUniqueMicroId();
    final now = DateTime.now().millisecondsSinceEpoch;
    final savedCards = <StudyCard>[];
    await db.transaction((txn) async {
      await txn.insert(
        'study_sets',
        <String, Object?>{
          'id': setId,
          'title': set.title.trim(),
          'folderId': set.folderId,
          'updatedAt': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete('study_cards',
          where: 'setId = ?', whereArgs: <Object>[setId]);
      for (var i = 0; i < set.cards.length; i++) {
        final card = set.cards[i];
        final cardId = await txn.insert('study_cards', <String, Object?>{
          if (card.id != null) 'id': card.id,
          'setId': setId,
          'term': card.term.trim(),
          'definition': card.definition.trim(),
          'position': i,
        });
        savedCards.add(card.copyWith(id: cardId));
      }
    });
    return StudySet(
      id: setId,
      title: set.title.trim(),
      folderId: set.folderId,
      updatedAt: now,
      cards: savedCards,
    );
  }

  @override
  Future<void> deleteSet(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn
          .delete('study_cards', where: 'setId = ?', whereArgs: <Object>[id]);
      await txn.delete('study_progress',
          where: 'setId = ?', whereArgs: <Object>[id]);
      await txn.delete('study_sets', where: 'id = ?', whereArgs: <Object>[id]);
    });
  }

  @override
  Future<List<StudyFolder>> getFolders() async {
    final db = await database;
    final rows =
        await db.query('study_folders', orderBy: 'name COLLATE NOCASE');
    return rows
        .map((row) =>
            StudyFolder(id: row['id'] as int, name: row['name'] as String))
        .toList();
  }

  @override
  Future<StudyFolder> createFolder(String name) async {
    final db = await database;
    final folder = StudyFolder(
      id: _nextUniqueMicroId(),
      name: name.trim(),
    );
    await db.insert('study_folders',
        <String, Object>{'id': folder.id, 'name': folder.name});
    return folder;
  }

  @override
  Future<void> deleteFolder(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('study_sets', <String, Object?>{'folderId': null},
          where: 'folderId = ?', whereArgs: <Object>[id]);
      await txn
          .delete('study_folders', where: 'id = ?', whereArgs: <Object>[id]);
    });
  }

  @override
  Future<StudyProgress> getProgress(int setId) async {
    final db = await database;
    final rows = await db.query('study_progress',
        where: 'setId = ?', whereArgs: <Object>[setId]);
    return StudyProgress.fromRow(rows.isEmpty ? null : rows.first);
  }

  @override
  Future<StudyProgress> saveProgress(int setId, StudyProgress progress) async {
    final db = await database;
    final updated = StudyProgress(
      reviewedIds: progress.reviewedIds.toSet().toList(),
      knownIds: progress.knownIds.toSet().toList(),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await db.insert(
        'study_progress',
        <String, Object>{
          'setId': setId,
          'reviewedIds': _encode(updated.reviewedIds),
          'knownIds': _encode(updated.knownIds),
          'updatedAt': updated.updatedAt,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
    return updated;
  }

  String _encode(List<int> ids) =>
      ids.toSet().toList().toString().replaceAll(' ', '');

  @override
  Future<List<Map<String, Object?>>> getGroups() async {
    final db = await database;
    return db.query('local_groups', orderBy: 'createdAt DESC');
  }

  @override
  Future<void> addGroup(String name) async {
    final db = await database;
    await db.insert('local_groups', <String, Object>{
      'id': _nextUniqueMicroId(),
      'name': name.trim(),
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  @override
  Future<void> deleteGroup(int id) async {
    final db = await database;
    await db.delete('local_groups', where: 'id = ?', whereArgs: <Object>[id]);
  }

  @override
  Future<List<AiChatMessage>> getAiChatMessages() async {
    final db = await database;
    final rows = await db.query('ai_chat_messages', orderBy: 'id ASC');
    return rows
        .map((row) => AiChatMessage(
              id: row['id'] as int,
              role: row['role'] as String,
              text: row['message'] as String,
              createdAt: row['createdAt'] as int,
            ))
        .toList();
  }

  @override
  Future<void> saveAiChatTurn(String userText, String assistantText) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      await txn.insert('ai_chat_messages', <String, Object>{
        'role': 'user',
        'message': userText,
        'createdAt': now,
      });
      await txn.insert('ai_chat_messages', <String, Object>{
        'role': 'model',
        'message': assistantText,
        'createdAt': now + 1,
      });
    });
  }

  @override
  Future<void> clearAiChatMessages() async {
    final db = await database;
    await db.delete('ai_chat_messages');
  }

  @override
  Future<List<MemorySentence>> getMemorySentences() async {
    final db = await database;
    final rows = await db.query('memory_sentences', orderBy: 'id DESC');
    return rows
        .map((row) => MemorySentence(
              id: row['id'] as int,
              words: row['words'] as String,
              sentence: row['sentence'] as String,
              createdAt: row['createdAt'] as int,
            ))
        .toList();
  }

  @override
  Future<MemorySentence> saveMemorySentence(
      String words, String sentence) async {
    final db = await database;
    final createdAt = DateTime.now().millisecondsSinceEpoch;
    final id = await db.insert('memory_sentences', <String, Object>{
      'words': words.trim(),
      'sentence': sentence.trim(),
      'createdAt': createdAt,
    });
    return MemorySentence(
      id: id,
      words: words.trim(),
      sentence: sentence.trim(),
      createdAt: createdAt,
    );
  }

  @override
  Future<void> clearMemorySentences() async {
    final db = await database;
    await db.delete('memory_sentences');
  }

  Future<void> _createAiTables(DatabaseExecutor executor) async {
    await executor.execute('''
      CREATE TABLE ai_chat_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        role TEXT NOT NULL,
        message TEXT NOT NULL,
        createdAt INTEGER NOT NULL
      )
    ''');
    await executor.execute('''
      CREATE TABLE memory_sentences (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        words TEXT NOT NULL,
        sentence TEXT NOT NULL,
        createdAt INTEGER NOT NULL
      )
    ''');
  }

  @override
  Future<void> clearAll() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('study_cards');
      await txn.delete('study_progress');
      await txn.delete('study_sets');
      await txn.delete('study_folders');
      await txn.delete('local_groups');
      await txn.delete('ai_chat_messages');
      await txn.delete('memory_sentences');
    });
  }
}
