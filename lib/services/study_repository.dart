import '../models/study_models.dart';

abstract interface class StudyRepository {
  Future<List<StudySet>> getSets();
  Future<StudySet> saveSet(StudySet set);
  Future<void> deleteSet(int id);
  Future<List<StudyFolder>> getFolders();
  Future<StudyFolder> createFolder(String name);
  Future<void> deleteFolder(int id);
  Future<StudyProgress> getProgress(int setId);
  Future<StudyProgress> saveProgress(int setId, StudyProgress progress);
  Future<List<Map<String, Object?>>> getGroups();
  Future<void> addGroup(String name);
  Future<void> deleteGroup(int id);
  Future<List<AiChatMessage>> getAiChatMessages();
  Future<void> saveAiChatTurn(String userText, String assistantText);
  Future<void> clearAiChatMessages();
  Future<List<MemorySentence>> getMemorySentences();
  Future<MemorySentence> saveMemorySentence(String words, String sentence);
  Future<void> clearMemorySentences();
  Future<void> clearAll();
}
