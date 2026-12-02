import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/gemini_api_service.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';
import 'settings_screen.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final _api = GeminiApiService();
  GeminiRequestController? _activeRequest;
  String? _pendingPrompt;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _activeRequest?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final prompt = _inputController.text.trim();
    if (prompt.isEmpty || _busy) return;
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
      _pendingPrompt = prompt;
      _inputController.clear();
      _activeRequest = request;
    });
    _scrollToBottom();
    try {
      final reply = await _api.chatReply(
        apiKey: apiKey,
        prompt: prompt,
        history: store.aiChatMessages,
        controller: request,
      );
      if (!mounted || request.isCancelled) return;
      await store.saveAiChatTurn(prompt, reply);
    } on GeminiRequestCancelled {
      if (mounted) _inputController.text = prompt;
    } on GeminiApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _inputController.text = prompt;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Xabar yuborilmadi. Qayta urinib ko‘ring.';
          _inputController.text = prompt;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _pendingPrompt = null;
          _activeRequest = null;
        });
        _scrollToBottom();
      }
    }
  }

  void _cancel() => _activeRequest?.cancel();

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Clear chat history?', maxLines: 1),
        content: const AppText(
          'Saved AI chat messages will be removed from this device.',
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
    try {
      await StudyStoreProvider.of(context).clearAiChatMessages();
    } catch (_) {
      if (mounted) setState(() => _error = 'Chat tarixini tozalab bo‘lmadi.');
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final messages = store.aiChatMessages;
    final pending = _pendingPrompt;
    return AppScaffold(
      title: 'AI chat',
      actions: <Widget>[
        IconButton(
          tooltip: 'Clear chat history',
          onPressed: messages.isEmpty || _busy ? null : _clearHistory,
          icon: const Icon(Icons.delete_outline_rounded),
        ),
      ],
      body: Column(
        children: <Widget>[
          if (messages.isEmpty && pending == null)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.auto_awesome_rounded, color: AppColors.yellow),
                      SizedBox(width: 10),
                      Expanded(
                        child: AppText(
                          'O‘qish, so‘z ma’nosi yoki mavzu haqida savol bering.',
                          maxLines: 2,
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              itemCount: messages.length + (pending == null ? 0 : 1),
              itemBuilder: (context, index) {
                if (index < messages.length) {
                  return _ChatBubble(message: messages[index]);
                }
                return _ChatBubble(
                  message: AiChatMessage(
                    id: -1,
                    role: 'user',
                    text: pending!,
                    createdAt: 0,
                  ),
                );
              },
            ),
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: <Widget>[
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: AppText('Javob tayyorlanmoqda…',
                        maxLines: 1, style: TextStyle(color: AppColors.muted)),
                  ),
                ],
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: GeminiErrorCard(
                message: _error!,
                onOpenSettings: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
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
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    enabled: !_busy,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Xabaringizni yozing',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox.square(
                  dimension: 48,
                  child: IconButton.filled(
                    tooltip: _busy ? 'Cancel request' : 'Send message',
                    onPressed: _busy ? _cancel : _send,
                    icon: Icon(_busy ? Icons.stop_rounded : Icons.send_rounded),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});
  final AiChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .84),
        child: Card(
          color: isUser ? AppColors.blue : AppColors.card,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: SelectableText(message.text),
          ),
        ),
      ),
    );
  }
}
