import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:study_space/models/study_models.dart';
import 'package:study_space/screens/basic_screens.dart';
import 'package:study_space/screens/ai_chat_screen.dart';
import 'package:study_space/screens/ai_tools_screen.dart';
import 'package:study_space/screens/blast_game_screen.dart';
import 'package:study_space/screens/folders_screen.dart';
import 'package:study_space/screens/home_screen.dart';
import 'package:study_space/screens/set_detail_screen.dart';
import 'package:study_space/screens/set_editor_screen.dart';
import 'package:study_space/screens/memory_sentence_screen.dart';
import 'package:study_space/screens/settings_screen.dart';
import 'package:study_space/screens/study_screen.dart';
import 'package:study_space/services/study_repository.dart';
import 'package:study_space/services/study_store.dart';
import 'package:study_space/widgets/app_theme.dart';

StudySet fixtureSet({int? folderId}) => StudySet(
      id: 42,
      title: 'Cellular biology',
      folderId: folderId,
      updatedAt: 100,
      cards: List<StudyCard>.generate(
        5,
        (index) => StudyCard(
          id: 100 + index,
          term: 'Term $index',
          definition: 'Definition $index',
        ),
      ),
    );

StudyFolder fixtureFolder() => const StudyFolder(id: 200, name: 'Biology');

class MemoryRepository implements StudyRepository {
  MemoryRepository({StudySet? initialSet, List<StudyFolder>? initialFolders})
      : _sets = <int, StudySet>{
          if (initialSet != null) initialSet.id!: initialSet,
        },
        _folders = <int, StudyFolder>{
          for (final folder in initialFolders ?? <StudyFolder>[])
            folder.id: folder,
        };

  final Map<int, StudySet> _sets;
  final Map<int, StudyFolder> _folders;
  final Map<int, StudyProgress> _progress = <int, StudyProgress>{};
  final Map<int, Map<String, Object?>> _groups = <int, Map<String, Object?>>{};
  final List<AiChatMessage> _chatMessages = <AiChatMessage>[];
  final List<MemorySentence> _memorySentences = <MemorySentence>[];
  int _nextId = 1000;

  @override
  Future<List<StudySet>> getSets() async => _sets.values.toList();

  @override
  Future<StudySet> saveSet(StudySet set) async {
    final id = set.id ?? _nextId++;
    final cards = set.cards
        .map((card) => card.copyWith(id: card.id ?? _nextId++))
        .toList();
    final saved = StudySet(
      id: id,
      title: set.title,
      folderId: set.folderId,
      cards: cards,
      updatedAt: 999,
    );
    _sets[id] = saved;
    return saved;
  }

  @override
  Future<void> deleteSet(int id) async {
    _sets.remove(id);
    _progress.remove(id);
  }

  @override
  Future<List<StudyFolder>> getFolders() async => _folders.values.toList();

  @override
  Future<StudyFolder> createFolder(String name) async {
    final folder = StudyFolder(id: _nextId++, name: name);
    _folders[folder.id] = folder;
    return folder;
  }

  @override
  Future<void> deleteFolder(int id) async {
    _folders.remove(id);
    for (final entry in _sets.entries.toList()) {
      if (entry.value.folderId == id)
        _sets[entry.key] = entry.value.copyWith(clearFolder: true);
    }
  }

  @override
  Future<StudyProgress> getProgress(int setId) async =>
      _progress[setId] ?? const StudyProgress();

  @override
  Future<StudyProgress> saveProgress(int setId, StudyProgress progress) async {
    _progress[setId] = progress;
    return progress;
  }

  @override
  Future<List<Map<String, Object?>>> getGroups() async =>
      _groups.values.toList();

  @override
  Future<void> addGroup(String name) async {
    final id = _nextId++;
    _groups[id] = <String, Object?>{'id': id, 'name': name, 'createdAt': id};
  }

  @override
  Future<void> deleteGroup(int id) async {
    _groups.remove(id);
  }

  @override
  Future<List<AiChatMessage>> getAiChatMessages() async =>
      List<AiChatMessage>.of(_chatMessages);

  @override
  Future<void> saveAiChatTurn(String userText, String assistantText) async {
    final now = _nextId++;
    _chatMessages.addAll(<AiChatMessage>[
      AiChatMessage(id: now, role: 'user', text: userText, createdAt: now),
      AiChatMessage(
        id: now + 1,
        role: 'model',
        text: assistantText,
        createdAt: now + 1,
      ),
    ]);
  }

  @override
  Future<void> clearAiChatMessages() async => _chatMessages.clear();

  @override
  Future<List<MemorySentence>> getMemorySentences() async =>
      List<MemorySentence>.of(_memorySentences);

  @override
  Future<MemorySentence> saveMemorySentence(
    String words,
    String sentence,
  ) async {
    final saved = MemorySentence(
      id: _nextId++,
      words: words,
      sentence: sentence,
      createdAt: _nextId,
    );
    _memorySentences.insert(0, saved);
    return saved;
  }

  @override
  Future<void> clearMemorySentences() async => _memorySentences.clear();

  @override
  Future<void> clearAll() async {
    _sets.clear();
    _folders.clear();
    _groups.clear();
    _chatMessages.clear();
    _memorySentences.clear();
    _progress.clear();
  }
}

Rect _globalSemanticsRect(WidgetTester tester, SemanticsNode node) {
  var rect = node.rect;
  SemanticsNode? current = node;
  while (current != null) {
    final transform = current.transform;
    if (transform != null) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
    current = current.parent;
  }
  final dpr = tester.view.devicePixelRatio;
  return Rect.fromLTRB(
    rect.left / dpr,
    rect.top / dpr,
    rect.right / dpr,
    rect.bottom / dpr,
  );
}

Future<void> _pumpDialogExit(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  await tester.pump();
}

Future<StudyStore> mountScreen(
  WidgetTester tester,
  Widget screen, {
  required Size size,
  StudySet? set,
  List<StudyFolder>? folders,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  final store = StudyStore(
    MemoryRepository(
      initialSet: set ??
          fixtureSet(
            folderId:
                folders == null || folders.isEmpty ? null : folders.first.id,
          ),
      initialFolders: folders ?? <StudyFolder>[fixtureFolder()],
    ),
  );
  await store.initialize();
  await tester.pumpWidget(
    StudyStoreProvider(
      store: store,
      child: MaterialApp(theme: buildAppTheme(), home: screen),
    ),
  );
  await tester.pump();
  if (screen is BlastGameScreen) {
    await tester.pump(const Duration(milliseconds: 20));
  } else {
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('main screens fit phone and tablet layouts without overflow', (
    tester,
  ) async {
    const sizes = <Size>[Size(360, 640), Size(411, 891), Size(900, 1200)];
    for (final size in sizes) {
      final set = fixtureSet(folderId: fixtureFolder().id);
      final folder = fixtureFolder();
      final screens = <Widget>[
        const HomeScreen(),
        const LibraryScreen(),
        const FoldersScreen(),
        FolderContentsScreen(folder: folder),
        const ProfileScreen(),
        const GroupsScreen(),
        const NotificationsScreen(),
        const ExpertSolutionsScreen(),
        const AiToolsScreen(),
        const AiChatScreen(),
        const MemorySentenceScreen(),
        const SettingsScreen(),
        SetEditorScreen(initialSet: set),
        SetDetailScreen(set: set),
        StudyScreen(set: set, mode: StudyMode.flashcards),
        StudyScreen(set: set, mode: StudyMode.learn),
        StudyScreen(set: set, mode: StudyMode.test),
        StudyScreen(set: set, mode: StudyMode.match),
        BlastGameScreen(set: set),
      ];
      for (final screen in screens) {
        final store = await mountScreen(
          tester,
          screen,
          size: size,
          set: set,
          folders: <StudyFolder>[folder],
        );
        await tester.pumpWidget(const SizedBox.shrink());
        store.dispose();
      }
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Blast input, pause, settings, sound and results work', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    final set = fixtureSet();
    final saved = <BlastProgress>[];
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: BlastGameScreen(
          set: set,
          onProgressChanged: (progress) async => saved.add(progress),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);

    String currentTerm() {
      final finder = find.byWidgetPredicate(
        (widget) =>
            widget is Text && RegExp(r'^Term \d+$').hasMatch(widget.data ?? ''),
      );
      return tester.widget<Text>(finder.first).data!;
    }

    Future<void> tapDefinition(String definition) async {
      final finder = find.semantics.byLabel(definition);
      final nodes = finder.evaluate().toList();
      expect(nodes, hasLength(1));
      await tester.tapAt(_globalSemanticsRect(tester, nodes.single).center);
      await tester.pump(const Duration(milliseconds: 20));
    }

    await tester.tap(find.byTooltip('Mute sound'));
    await tester.pump();
    expect(find.byTooltip('Turn sound on'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Game settings'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await _pumpDialogExit(tester);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(find.text('Paused'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tap(find.text('Resume'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byTooltip('Close game'));
    await tester.pumpAndSettle();
    expect(find.text('Leave this game?'), findsOneWidget);
    await tester.tap(find.text('Keep playing'));
    await _pumpDialogExit(tester);

    var term = currentTerm();
    var correct = set.cards.firstWhere((card) => card.term == term).definition;
    final wrong = set.cards.map((card) => card.definition).firstWhere(
          (definition) =>
              definition != correct &&
              find.semantics.byLabel(definition).evaluate().isNotEmpty,
        );
    await tapDefinition(wrong);
    expect(currentTerm(), term);
    expect(find.textContaining('Incorrect — shield lost.'), findsOneWidget);
    await tapDefinition(correct);
    expect(find.text('10 / 50'), findsOneWidget);

    term = currentTerm();
    correct = set.cards.firstWhere((card) => card.term == term).definition;
    final wrongChoices = set.cards
        .map((card) => card.definition)
        .where((definition) => definition != correct)
        .where(
          (definition) =>
              find.semantics.byLabel(definition).evaluate().isNotEmpty,
        )
        .take(2)
        .toList();
    expect(wrongChoices, hasLength(2));
    for (final choice in wrongChoices) {
      await tapDefinition(choice);
    }
    expect(find.text('Mission complete'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
    expect(find.text('Back to set'), findsOneWidget);
    await tester.pump();
    expect(saved, isNotEmpty);
    expect(saved.last.gamesPlayed, 1);

    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('Blast timer, impact and asteroid spacing work at three sizes', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final set = fixtureSet();
    for (final size in <Size>[
      const Size(360, 640),
      const Size(411, 891),
      const Size(900, 1200),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: BlastGameScreen(set: set),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(tester.takeException(), isNull);

      void expectAsteroidsStaySeparated() {
        final rects = set.cards
            .map((card) => find.semantics.byLabel(card.definition).evaluate())
            .where((nodes) => nodes.isNotEmpty)
            .map((nodes) => _globalSemanticsRect(tester, nodes.first))
            .toList();
        expect(rects, hasLength(4));
        for (var i = 0; i < rects.length; i++) {
          expect(rects[i].left, greaterThanOrEqualTo(0));
          expect(rects[i].right, lessThanOrEqualTo(size.width));
          for (var j = i + 1; j < rects.length; j++) {
            final required = (rects[i].width + rects[j].width) / 2;
            expect(
              (rects[i].center - rects[j].center).distance,
              greaterThanOrEqualTo(required),
            );
          }
        }
      }

      expectAsteroidsStaySeparated();
      await tester.pump(const Duration(seconds: 8));
      expectAsteroidsStaySeparated();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: BlastGameScreen(set: set),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 40));
    expect(find.textContaining('Round missed:'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: BlastGameScreen(set: set),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Round timer: 15 seconds'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(seconds: 16));
    expect(find.textContaining('Round missed:'), findsOneWidget);
    expect(tester.takeException(), isNull);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('create set validates and saves terms and definitions', (
    tester,
  ) async {
    const size = Size(360, 640);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    final repository = MemoryRepository(
      initialFolders: <StudyFolder>[fixtureFolder()],
    );
    final store = StudyStore(repository);
    await store.initialize();
    await tester.pumpWidget(
      StudyStoreProvider(
        store: store,
        child: MaterialApp(theme: buildAppTheme(), home: const HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Create a set'));
    await tester.pumpAndSettle();
    expect(find.text('Create a set'), findsOneWidget);
    Future<void> enter(int index, String value) async {
      final field = find.byType(TextFormField).at(index);
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.enterText(field, value);
    }

    await enter(0, 'New vocabulary');
    await enter(1, 'First term');
    await enter(2, 'First definition');
    await enter(3, 'Second term');
    await enter(4, 'Second definition');
    await tester.ensureVisible(find.text('Save set'));
    await tester.tap(find.text('Save set'));
    await tester.pumpAndSettle();
    expect(store.sets.map((item) => item.title), contains('New vocabulary'));
    expect(store.sets.first.cards, hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('flashcards, learn, test, and match save review progress', (
    tester,
  ) async {
    const size = Size(360, 640);
    final set = fixtureSet();

    final flashStore = await mountScreen(
      tester,
      StudyScreen(set: set, mode: StudyMode.flashcards),
      size: size,
      set: set,
    );
    await tester.tap(find.text('Tap to flip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Know'));
    await tester.pumpAndSettle();
    expect(flashStore.reviewedCount(set), 1);
    await tester.pumpWidget(const SizedBox.shrink());
    flashStore.dispose();

    final learnStore = await mountScreen(
      tester,
      StudyScreen(set: set, mode: StudyMode.learn),
      size: size,
      set: set,
    );
    await tester.tap(find.text('Definition 0'));
    await tester.pumpAndSettle();
    expect(find.text('Correct'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    learnStore.dispose();

    final testStore = await mountScreen(
      tester,
      StudyScreen(set: set, mode: StudyMode.test),
      size: size,
      set: set,
    );
    await tester.tap(find.text('Definition 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('TEST · WRITTEN'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Definition 1');
    await tester.tap(find.text('Check answer'));
    await tester.pumpAndSettle();
    expect(find.text('Correct'), findsOneWidget);
    expect(testStore.reviewedCount(set), 2);
    await tester.pumpWidget(const SizedBox.shrink());
    testStore.dispose();

    final matchStore = await mountScreen(
      tester,
      StudyScreen(set: set, mode: StudyMode.match),
      size: size,
      set: set,
    );
    await tester.tap(find.text('Term 2'));
    await tester.pump();
    await tester.tap(find.text('Definition 2'));
    await tester.pumpAndSettle();
    expect(matchStore.reviewedCount(set), 1);
    await tester.pumpWidget(const SizedBox.shrink());
    matchStore.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('folder create and add-set actions update local library', (
    tester,
  ) async {
    const size = Size(411, 891);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    final set = fixtureSet();
    final repository = MemoryRepository(initialSet: set);
    final store = StudyStore(repository);
    await store.initialize();
    await tester.pumpWidget(
      StudyStoreProvider(
        store: store,
        child: MaterialApp(theme: buildAppTheme(), home: const FoldersScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Science');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(store.folders, hasLength(1));
    final folder = store.folders.single;

    await tester.tap(find.text('Science'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add or remove sets'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile).first);
    await tester.tap(find.text('Save folder'));
    await tester.pumpAndSettle();
    expect(store.sets.single.folderId, folder.id);
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
