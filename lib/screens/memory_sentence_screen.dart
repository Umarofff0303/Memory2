import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/gemini_api_service.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';
import 'settings_screen.dart';

class MemorySentenceScreen extends StatefulWidget {
  const MemorySentenceScreen({super.key});

  @override
  State<MemorySentenceScreen> createState() => _MemorySentenceScreenState();
}

class _MemorySentenceScreenState extends State<MemorySentenceScreen> {
  final _wordsController = TextEditingController();
  final _api = GeminiApiService();
  GeminiRequestController? _activeRequest;
  MemorySentence? _result;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _activeRequest?.cancel();
    _wordsController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final words = _wordsController.text.trim();
    if (words.isEmpty) {
      setState(
          () => _error = 'Avval yodlamoqchi bo‘lgan so‘zlaringizni kiriting.');
      return;
    }
    final store = StudyStoreProvider.of(context);
    final apiKey = store.geminiApiKey;
    if (apiKey == null || apiKey.isEmpty) {
      setState(() => _error = 'Avval Settings’da Gemini API key kiriting.');
      return;
    }
    final request = GeminiRequestController();
    setState(() {
      _busy = true;
      _error = null;
      _activeRequest = request;
    });
    try {
      final sentence = await _api.memorySentence(
        apiKey: apiKey,
        words: words,
        controller: request,
      );
      if (!mounted || request.isCancelled) return;
      final saved = await store.saveMemorySentence(words, sentence);
      if (mounted) setState(() => _result = saved);
    } on GeminiRequestCancelled {
      if (mounted) setState(() => _error = 'So‘rov bekor qilindi.');
    } on GeminiApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Gap yaratilmadi. Qayta urinib ko‘ring.');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _activeRequest = null;
        });
      }
    }
  }

  Future<void> _clearHistory(StudyStore store) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Clear saved sentences?', maxLines: 1),
        content: const AppText(
          'Saved memory sentences will be removed from this device.',
          maxLines: 3,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Cancel', maxLines: 1),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText('Clear', maxLines: 1),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await store.clearMemorySentences();
    setState(() => _result = null);
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    return AppScaffold(
      title: 'Memory sentence',
      actions: <Widget>[
        IconButton(
          tooltip: 'Clear saved sentences',
          onPressed: store.memorySentences.isEmpty || _busy
              ? null
              : () => _clearHistory(store),
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          const AppText(
            'So‘zlarni yodlash osonroq bo‘lsin',
            maxLines: 2,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const AppText(
            'So‘zlarni vergul yoki yangi qatordan ajrating. Gemini ularning barchasini ishlatib, qisqa o‘zbekcha gap tuzadi.',
            maxLines: 4,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _wordsController,
            enabled: !_busy,
            minLines: 3,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Yodlanadigan so‘zlar',
              hintText: 'masalan: apple, river, brave',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          if (_busy)
            Row(
              children: <Widget>[
                const Expanded(
                  child: AppButton(
                    label: 'So‘rov yuborildi…',
                    onPressed: null,
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    tooltip: 'Cancel request',
                    onPressed: () => _activeRequest?.cancel(),
                    icon: const Icon(Icons.stop_rounded),
                  ),
                ),
              ],
            )
          else
            AppButton(
              label: 'Gap tuzib ber',
              icon: Icons.auto_awesome_rounded,
              onPressed: _generate,
            ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            GeminiErrorCard(
              message: _error!,
              onOpenSettings: () async {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
                );
                if (!mounted) return;
                final hasKey =
                    StudyStoreProvider.of(this.context)
                            .geminiApiKey
                            ?.isNotEmpty ??
                        false;
                if (hasKey && (_error?.contains('Settings') ?? false)) {
                  setState(() => _error = null);
                }
              },
            ),
          ],
          if (_result != null) ...<Widget>[
            const SizedBox(height: 18),
            _SentenceCard(sentence: _result!, selected: true),
          ],
          if (store.memorySentences.isNotEmpty) ...<Widget>[
            const SizedBox(height: 26),
            const AppText('Oldingi gaplar',
                maxLines: 1,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final item in store.memorySentences)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => _result = item),
                  child: _SentenceCard(
                    sentence: item,
                    selected: _result?.id == item.id,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SentenceCard extends StatelessWidget {
  const _SentenceCard({required this.sentence, required this.selected});
  final MemorySentence sentence;
  final bool selected;

  @override
  Widget build(BuildContext context) => Card(
        color: selected ? AppColors.elevated : AppColors.card,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AppText(sentence.words,
                  maxLines: 3,
                  style: const TextStyle(
                      color: AppColors.yellow, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SelectableText(
                sentence.sentence,
                style: const TextStyle(fontSize: 17, height: 1.3),
              ),
            ],
          ),
        ),
      );
}
