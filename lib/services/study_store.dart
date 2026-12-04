import 'package:flutter/widgets.dart';

import '../models/study_models.dart';
import 'gemini_key_storage.dart';
import 'study_repository.dart';

class StudyStore extends ChangeNotifier {
  StudyStore(this._database, {GeminiKeyStorage? keyStorage})
      : _keyStorage = keyStorage ?? MemoryGeminiKeyStorage();

  final StudyRepository _database;
  final GeminiKeyStorage _keyStorage;
  List<StudySet> sets = <StudySet>[];
  List<StudyFolder> folders = <StudyFolder>[];
  List<Map<String, Object?>> groups = <Map<String, Object?>>[];
  List<AiChatMessage> aiChatMessages = <AiChatMessage>[];
  List<MemorySentence> memorySentences = <MemorySentence>[];
  String? geminiApiKey;
  Object? keyStorageError;
  final Map<int, StudyProgress> _progress = <int, StudyProgress>{};
  final Map<int, Future<void>> _progressQueue = <int, Future<void>>{};
  bool isLoading = true;
  Object? loadError;

  Future<void> initialize() async {
    isLoading = true;
    loadError = null;
    notifyListeners();
    try {
      try {
        geminiApiKey = await _keyStorage.read();
        keyStorageError = null;
      } catch (error) {
        keyStorageError = error;
      }
      await reload();
    } catch (error) {
      loadError = error;
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> reload() async {
    final loadedSets = await _database.getSets();
    final loadedFolders = await _database.getFolders();
    final loadedGroups = await _database.getGroups();
    final loadedChat = await _database.getAiChatMessages();
    final loadedMemorySentences = await _database.getMemorySentences();
    final loadedProgress = <int, StudyProgress>{};
    for (final set in loadedSets) {
      final id = set.id!;
      loadedProgress[id] = await _database.getProgress(id);
    }
    sets = loadedSets;
    folders = loadedFolders;
    groups = loadedGroups;
    aiChatMessages = loadedChat;
    memorySentences = loadedMemorySentences;
    _progress
      ..clear()
      ..addAll(loadedProgress);
    loadError = null;
    isLoading = false;
    notifyListeners();
  }

  StudyProgress progressFor(StudySet set) =>
      _progress[set.id] ?? const StudyProgress();

  int reviewedCount(StudySet set) {
    final ids = set.cards.map((card) => card.id).whereType<int>().toSet();
    return progressFor(set).reviewedIds.where(ids.contains).length;
  }

  int knownCount(StudySet set) {
    final ids = set.cards.map((card) => card.id).whereType<int>().toSet();
    return progressFor(set).knownIds.where(ids.contains).length;
  }

  Future<StudySet> saveSet(StudySet set) async {
    final saved = await _database.saveSet(set);
    final index = sets.indexWhere((item) => item.id == saved.id);
    if (index < 0) {
      sets = <StudySet>[saved, ...sets];
    } else {
      final updated = List<StudySet>.of(sets);
      updated[index] = saved;
      sets = updated..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    notifyListeners();
    return saved;
  }

  Future<void> deleteSet(StudySet set) async {
    if (set.id == null) return;
    await _database.deleteSet(set.id!);
    sets = sets.where((item) => item.id != set.id).toList();
    _progress.remove(set.id);
    notifyListeners();
  }

  Future<StudyFolder> createFolder(String name) async {
    final folder = await _database.createFolder(name);
    folders = <StudyFolder>[...folders, folder]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    notifyListeners();
    return folder;
  }

  Future<void> deleteFolder(StudyFolder folder) async {
    await _database.deleteFolder(folder.id);
    folders = folders.where((item) => item.id != folder.id).toList();
    sets = sets
        .map((set) =>
            set.folderId == folder.id ? set.copyWith(clearFolder: true) : set)
        .toList();
    notifyListeners();
  }

  Future<void> putInFolder(StudySet set, int? folderId) async {
    await saveSet(
        set.copyWith(folderId: folderId, clearFolder: folderId == null));
  }

  Future<void> reviewCard(StudySet set, StudyCard card, {bool? known}) async {
    final setId = set.id;
    final cardId = card.id;
    if (setId == null || cardId == null) return;
    final previous = progressFor(set);
    final reviewed = <int>{...previous.reviewedIds, cardId};
    final knownIds = <int>{...previous.knownIds};
    if (known == true) knownIds.add(cardId);
    if (known == false) knownIds.remove(cardId);
    final optimistic = StudyProgress(
      reviewedIds: reviewed.toList(),
      knownIds: knownIds.toList(),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _progress[setId] = optimistic;
    notifyListeners();

    // Serialize DB writes per set so fast card swipes never overwrite each other.
    final prior = _progressQueue[setId] ?? Future<void>.value();
    final next = prior.catchError((Object _) {}).then((_) async {
      final latest = _progress[setId] ?? optimistic;
      final saved = await _database.saveProgress(setId, latest);
      if (identical(_progress[setId], latest)) {
        _progress[setId] = saved;
      }
    });
    _progressQueue[setId] = next;
    try {
      await next;
    } catch (_) {
      if (identical(_progress[setId], optimistic)) {
        _progress[setId] = previous;
        notifyListeners();
      }
      rethrow;
    }
  }

  Future<void> createGroup(String name) async {
    await _database.addGroup(name);
    groups = await _database.getGroups();
    notifyListeners();
  }

  Future<void> deleteGroup(int id) async {
    await _database.deleteGroup(id);
    groups = await _database.getGroups();
    notifyListeners();
  }

  Future<void> setGeminiApiKey(String? value) async {
    final normalized = normalizeApiKey(value);
    final sanitized = normalized.isEmpty ? null : normalized;
    await _keyStorage.write(sanitized);
    geminiApiKey = sanitized;
    keyStorageError = null;
    notifyListeners();
  }

  Future<void> saveAiChatTurn(String userText, String assistantText) async {
    await _database.saveAiChatTurn(userText, assistantText);
    aiChatMessages = await _database.getAiChatMessages();
    notifyListeners();
  }

  Future<void> clearAiChatMessages() async {
    await _database.clearAiChatMessages();
    aiChatMessages = <AiChatMessage>[];
    notifyListeners();
  }

  Future<MemorySentence> saveMemorySentence(
      String words, String sentence) async {
    final saved = await _database.saveMemorySentence(words, sentence);
    memorySentences = <MemorySentence>[saved, ...memorySentences];
    notifyListeners();
    return saved;
  }

  Future<void> clearMemorySentences() async {
    await _database.clearMemorySentences();
    memorySentences = <MemorySentence>[];
    notifyListeners();
  }

  Future<void> clearAll() async {
    await _database.clearAll();
    await _keyStorage.write(null);
    sets = <StudySet>[];
    folders = <StudyFolder>[];
    groups = <Map<String, Object?>>[];
    aiChatMessages = <AiChatMessage>[];
    memorySentences = <MemorySentence>[];
    geminiApiKey = null;
    keyStorageError = null;
    _progress.clear();
    _progressQueue.clear();
    notifyListeners();
  }
}

class StudyStoreProvider extends InheritedNotifier<StudyStore> {
  const StudyStoreProvider(
      {super.key, required StudyStore store, required super.child})
      : super(notifier: store);

  static StudyStore of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<StudyStoreProvider>();
    assert(
        provider != null, 'StudyStoreProvider is missing from the widget tree');
    return provider!.notifier!;
  }
}
