import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/gemini_key_storage.dart';
import 'services/local_database.dart';
import 'services/study_store.dart';
import 'widgets/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StudySpaceApp());
}

class StudySpaceApp extends StatefulWidget {
  const StudySpaceApp({super.key});

  @override
  State<StudySpaceApp> createState() => _StudySpaceAppState();
}

class _StudySpaceAppState extends State<StudySpaceApp> {
  late final StudyStore _store = StudyStore(
    LocalDatabase(),
    keyStorage: SecureGeminiKeyStorage(),
  );

  @override
  void initState() {
    super.initState();
    _store.initialize();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StudyStoreProvider(
        store: _store,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Quizlet',
          theme: buildAppTheme(),
          home: const HomeScreen(),
        ),
      );
}
