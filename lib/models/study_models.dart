import 'dart:convert';

class StudyCard {
  const StudyCard({this.id, required this.term, required this.definition});

  final int? id;
  final String term;
  final String definition;

  StudyCard copyWith({int? id, String? term, String? definition}) => StudyCard(
    id: id ?? this.id,
    term: term ?? this.term,
    definition: definition ?? this.definition,
  );
}

class StudySet {
  const StudySet({
    this.id,
    required this.title,
    required this.cards,
    this.folderId,
    this.updatedAt = 0,
  });

  final int? id;
  final String title;
  final List<StudyCard> cards;
  final int? folderId;
  final int updatedAt;

  StudySet copyWith({
    int? id,
    String? title,
    List<StudyCard>? cards,
    int? folderId,
    bool clearFolder = false,
    int? updatedAt,
  }) => StudySet(
    id: id ?? this.id,
    title: title ?? this.title,
    cards: cards ?? this.cards,
    folderId: clearFolder ? null : (folderId ?? this.folderId),
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

class StudyFolder {
  const StudyFolder({required this.id, required this.name});
  final int id;
  final String name;
}

class StudyProgress {
  const StudyProgress({
    this.reviewedIds = const <int>[],
    this.knownIds = const <int>[],
    this.updatedAt = 0,
  });

  final List<int> reviewedIds;
  final List<int> knownIds;
  final int updatedAt;

  factory StudyProgress.fromRow(Map<String, Object?>? row) {
    if (row == null) return const StudyProgress();
    List<int> readIds(String? source) {
      if (source == null || source.isEmpty) return <int>[];
      try {
        return (jsonDecode(source) as List<dynamic>).whereType<int>().toList();
      } on FormatException {
        return <int>[];
      }
    }

    return StudyProgress(
      reviewedIds: readIds(row['reviewedIds'] as String?),
      knownIds: readIds(row['knownIds'] as String?),
      updatedAt: row['updatedAt'] as int? ?? 0,
    );
  }
}

class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
  });

  final int id;
  final String role;
  final String text;
  final int createdAt;
}

class MemorySentence {
  const MemorySentence({
    required this.id,
    required this.words,
    required this.sentence,
    required this.createdAt,
  });

  final int id;
  final String words;
  final String sentence;
  final int createdAt;
}

class BlastProgress {
  const BlastProgress({
    this.bestScore = 0,
    this.totalCorrect = 0,
    this.totalAttempts = 0,
    this.gamesPlayed = 0,
    this.updatedAt = 0,
  });

  final int bestScore;
  final int totalCorrect;
  final int totalAttempts;
  final int gamesPlayed;
  final int updatedAt;

  factory BlastProgress.fromRow(Map<String, Object?>? row) => row == null
      ? const BlastProgress()
      : BlastProgress(
          bestScore: row['bestScore'] as int? ?? 0,
          totalCorrect: row['totalCorrect'] as int? ?? 0,
          totalAttempts: row['totalAttempts'] as int? ?? 0,
          gamesPlayed: row['gamesPlayed'] as int? ?? 0,
          updatedAt: row['updatedAt'] as int? ?? 0,
        );
}
