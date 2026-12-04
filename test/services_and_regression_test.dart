import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:study_space/models/study_models.dart';
import 'package:study_space/screens/ai_chat_screen.dart';
import 'package:study_space/screens/set_editor_screen.dart';
import 'package:study_space/screens/settings_screen.dart';
import 'package:study_space/screens/study_screen.dart';
import 'package:study_space/services/gemini_api_service.dart';
import 'package:study_space/services/gemini_key_storage.dart';
import 'package:study_space/services/study_repository.dart';
import 'package:study_space/services/study_store.dart';
import 'package:study_space/widgets/app_theme.dart';

class _DelayedProgressRepo implements StudyRepository {
  final Completer<void> firstSaveGate = Completer<void>();
  bool blockFirstSave = true;
  StudyProgress stored = const StudyProgress();
  int saveCalls = 0;

  @override
  Future<StudyProgress> saveProgress(int setId, StudyProgress progress) async {
    saveCalls++;
    if (blockFirstSave && saveCalls == 1) {
      await firstSaveGate.future;
    }
    stored = progress;
    return progress;
  }

  @override
  Future<StudyProgress> getProgress(int setId) async => stored;

  @override
  Future<List<StudySet>> getSets() async => <StudySet>[];

  @override
  Future<StudySet> saveSet(StudySet set) async => set;

  @override
  Future<void> deleteSet(int id) async {}

  @override
  Future<List<StudyFolder>> getFolders() async => <StudyFolder>[];

  @override
  Future<StudyFolder> createFolder(String name) async =>
      StudyFolder(id: 1, name: name);

  @override
  Future<void> deleteFolder(int id) async {}

  @override
  Future<List<Map<String, Object?>>> getGroups() async =>
      <Map<String, Object?>>[];

  @override
  Future<void> addGroup(String name) async {}

  @override
  Future<void> deleteGroup(int id) async {}

  @override
  Future<List<AiChatMessage>> getAiChatMessages() async => <AiChatMessage>[];

  @override
  Future<void> saveAiChatTurn(String userText, String assistantText) async {}

  @override
  Future<void> clearAiChatMessages() async {}

  @override
  Future<List<MemorySentence>> getMemorySentences() async => <MemorySentence>[];

  @override
  Future<MemorySentence> saveMemorySentence(
    String words,
    String sentence,
  ) async =>
      MemorySentence(id: 1, words: words, sentence: sentence, createdAt: 1);

  @override
  Future<void> clearMemorySentences() async {}

  @override
  Future<void> clearAll() async {}
}

String _geminiOk(String text) => jsonEncode(<String, Object?>{
      'candidates': <Object?>[
        <String, Object?>{
          'content': <String, Object?>{
            'parts': <Object?>[
              <String, Object?>{'text': text},
            ],
          },
        },
      ],
    });

void main() {
  test('GeminiApiService sends recent 24 history turns starting with user',
      () async {
    Map<String, dynamic>? capturedBody;
    var calls = 0;

    final api = GeminiApiService(
      clientFactory: () => MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response('{"error":{"message":"busy"}}', 503);
        }
        capturedBody = jsonDecode(request.body) as Map<String, dynamic>;
        expect(request.headers['x-goog-api-key'], 'test-key');
        return http.Response(_geminiOk('Salom!'), 200);
      }),
    );

    // Build 30 messages (indices 0..29); last 24 slice starts at 6 ('model').
    // Service should drop leading 'model' turn(s) and keep latest user messages.
    final history = <AiChatMessage>[
      for (var i = 0; i < 30; i++)
        AiChatMessage(
          id: i + 1,
          role: i.isEven ? 'user' : 'model',
          text: i == 7 ? '   ' : 'Msg $i',
          createdAt: i,
        ),
    ];

    final reply = await api.chatReply(
      apiKey: ' test-key ',
      prompt: 'Latest prompt',
      history: history,
      controller: GeminiRequestController(),
    );

    expect(reply, 'Salom!');
    expect(calls, 2);
    final contents = capturedBody!['contents'] as List<dynamic>;
    expect((contents.first as Map<String, dynamic>)['role'], 'user');
    final texts = contents
        .map((e) => ((e as Map<String, dynamic>)['parts'] as List<dynamic>)
            .first['text'] as String)
        .toList();
    expect(texts, contains('Msg 29'));
    expect(texts, contains('Latest prompt'));
    expect(texts, isNot(contains('Msg 0')));
    expect(texts, isNot(contains('   ')));
  });

  test('GeminiApiService distinguishes 400 payload error, 401 auth, and cancel',
      () async {
    final badRequestApi = GeminiApiService(
      clientFactory: () => MockClient((_) async => http.Response(
            '{"error":{"message":"Invalid JSON payload"}}',
            400,
          )),
    );
    await expectLater(
      () => badRequestApi.memorySentence(
        apiKey: 'k',
        words: 'apple',
        controller: GeminiRequestController(),
      ),
      throwsA(
        isA<GeminiApiException>().having(
          (e) => e.message,
          'message',
          allOf(contains('400'), contains('Invalid JSON payload')),
        ),
      ),
    );

    final authApi = GeminiApiService(
      clientFactory: () => MockClient((_) async => http.Response(
            '{"error":{"message":"API_KEY_INVALID"}}',
            401,
          )),
    );
    await expectLater(
      () => authApi.memorySentence(
        apiKey: 'bad',
        words: 'apple',
        controller: GeminiRequestController(),
      ),
      throwsA(
        isA<GeminiApiException>().having(
          (e) => e.message,
          'message',
          contains('Settings'),
        ),
      ),
    );

    final cancelCtrl = GeminiRequestController()..cancel();
    await expectLater(
      () => authApi.memorySentence(
        apiKey: 'k',
        words: 'apple',
        controller: cancelCtrl,
      ),
      throwsA(isA<GeminiRequestCancelled>()),
    );
  });

  test('StudyStore.reviewCard preserves rapid concurrent reviews', () async {
    final repo = _DelayedProgressRepo();
    final store = StudyStore(repo);
    await store.initialize();

    const set = StudySet(
      id: 7,
      title: 'Fast Swipe',
      cards: <StudyCard>[
        StudyCard(id: 1, term: 'a', definition: '1'),
        StudyCard(id: 2, term: 'b', definition: '2'),
      ],
    );

    final first = store.reviewCard(set, set.cards[0], known: true);
    final second = store.reviewCard(set, set.cards[1], known: false);
    repo.firstSaveGate.complete();
    await Future.wait(<Future<void>>[first, second]);

    expect(store.progressFor(set).reviewedIds, containsAll(<int>[1, 2]));
    expect(store.progressFor(set).knownIds, <int>[1]);
    expect(repo.stored.reviewedIds, containsAll(<int>[1, 2]));
    store.dispose();
  });

  testWidgets(
      'SetEditorScreen handles missing folder, Settings key flow & written apostrophes',
      (tester) async {
    final repo = _DelayedProgressRepo();
    final storage = MemoryGeminiKeyStorage();
    final store = StudyStore(repo, keyStorage: storage);
    await store.initialize();

    // Missing folderId=999 must not crash DropdownButtonFormField.
    const orphanSet = StudySet(
      id: 11,
      title: 'Orphan',
      folderId: 999,
      cards: <StudyCard>[
        StudyCard(id: 1, term: 't1', definition: 'd1'),
        StudyCard(id: 2, term: 't2', definition: 'd2'),
      ],
    );
    await tester.pumpWidget(
      StudyStoreProvider(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const SetEditorScreen(initialSet: orphanSet),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('No folder'), findsOneWidget);

    // AiChatScreen missing key -> Settings -> save key clears stale Settings banner.
    await tester.pumpWidget(
      StudyStoreProvider(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const AiChatScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Salom');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pumpAndSettle();
    expect(find.text('Open Settings'), findsOneWidget);

    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'AIzaValidTestKey');
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    expect(store.geminiApiKey, 'AIzaValidTestKey');

    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pop();
    await tester.pumpAndSettle();
    expect(find.text('Open Settings'), findsNothing);

    // Written answer normalization handles apostrophe variants cleanly.
    const uzbekSet = StudySet(
      id: 12,
      title: 'Uzbek',
      cards: <StudyCard>[
        StudyCard(id: 9, term: 'first', definition: 'birinchi'),
        StudyCard(id: 10, term: 'second', definition: "o'qimoq"),
      ],
    );
    await tester.pumpWidget(
      StudyStoreProvider(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const StudyScreen(set: uzbekSet, mode: StudyMode.test),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('birinchi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('TEST · WRITTEN'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  O‘QIMOQ  ');
    await tester.tap(find.text('Check answer'));
    await tester.pumpAndSettle();
    expect(find.text('Correct'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });

  test('normalizeApiKey & GeminiApiService model fallback, thought filter, and blockReason',
      () async {
    expect(normalizeApiKey('  "AIza-test\n123"  '), 'AIza-test123');
    expect(normalizeApiKey(" ' ' "), '');

    final storage = MemoryGeminiKeyStorage();
    await storage.write(' “AIza-saved\nkey” ');
    expect(await storage.read(), 'AIza-savedkey');

    final hitUrls = <String>[];
    String? sentHeaderKey;
    final api = GeminiApiService(
      clientFactory: () => MockClient((request) async {
        hitUrls.add(request.url.toString());
        sentHeaderKey = request.headers['x-goog-api-key'];
        if (hitUrls.length == 1) {
          return http.Response(
            '{"error":{"message":"models/gemini-3.5-flash-lite is not found"}}',
            404,
          );
        }
        return http.Response(
          jsonEncode(<String, Object>{
            'candidates': <Map<String, Object>>[
              <String, Object>{
                'finishReason': 'STOP',
                'content': <String, Object>{
                  'parts': <Map<String, Object>>[
                    <String, Object>{
                      'thought': true,
                      'text': 'internal reasoning should stay hidden',
                    },
                    <String, Object>{'text': 'Salom, tayyorman!'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      }),
    );

    final reply = await api.memorySentence(
      apiKey: ' "AIza-pasted\nkey" ',
      words: 'apple',
      controller: GeminiRequestController(),
    );
    expect(reply, 'Salom, tayyorman!');
    expect(sentHeaderKey, 'AIza-pastedkey');
    expect(hitUrls.length, 2);
    expect(hitUrls.first, contains('gemini-3.5-flash-lite'));
    expect(hitUrls.last, contains('gemini-3.8-flash'));
    expect(api.activeModel, 'gemini-3.8-flash');

    // Empty / quote-only API key fails before making network requests.
    var networkCalls = 0;
    final blockedApi = GeminiApiService(
      clientFactory: () => MockClient((_) async {
        networkCalls++;
        return http.Response(
          jsonEncode(<String, Object>{
            'promptFeedback': <String, String>{'blockReason': 'SAFETY'},
          }),
          200,
        );
      }),
    );
    await expectLater(
      () => blockedApi.testApiKey(' "" '),
      throwsA(
        isA<GeminiApiException>()
            .having((e) => e.message, 'message', contains('Settings')),
      ),
    );
    expect(networkCalls, 0);

    await expectLater(
      () => blockedApi.testApiKey('valid-key'),
      throwsA(
        isA<GeminiApiException>()
            .having((e) => e.message, 'message', contains('SAFETY')),
      ),
    );
  });

  testWidgets('SettingsScreen Test key verifies and stores normalized key',
      (WidgetTester tester) async {
    final repo = _DelayedProgressRepo()..blockFirstSave = false;
    final store = StudyStore(repo);
    await store.initialize();

    String? receivedKey;
    final api = GeminiApiService(
      clientFactory: () => MockClient((request) async {
        receivedKey = request.headers['x-goog-api-key'];
        return http.Response(
          jsonEncode(<String, Object>{
            'candidates': <Map<String, Object>>[
              <String, Object>{
                'content': <String, Object>{
                  'parts': <Map<String, String>>[
                    <String, String>{'text': 'OK'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      }),
    );

    await tester.pumpWidget(
      StudyStoreProvider(
        store: store,
        child: MaterialApp(
          theme: buildAppTheme(),
          home: SettingsScreen(apiService: api),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '  "AIzaVerified99"  ');
    await tester.tap(find.text('Test key'));
    await tester.pumpAndSettle();

    expect(receivedKey, 'AIzaVerified99');
    expect(store.geminiApiKey, 'AIzaVerified99');
    expect(find.textContaining('Kalit ishlayapti'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
}
