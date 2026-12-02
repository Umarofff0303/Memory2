import 'package:flutter/material.dart';

import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';
import 'ai_chat_screen.dart';
import 'memory_sentence_screen.dart';

class AiToolsScreen extends StatelessWidget {
  const AiToolsScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
        title: 'AI study tools',
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const AppText(
              'Study with AI',
              maxLines: 1,
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            const AppText(
              'Use your Gemini key for a study chat or a memorable sentence.',
              maxLines: 2,
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            _ToolCard(
              icon: Icons.forum_rounded,
              title: 'AI chat',
              detail: 'Ask questions about the topics you are studying.',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const AiChatScreen()),
              ),
            ),
            const SizedBox(height: 12),
            _ToolCard(
              icon: Icons.psychology_alt_rounded,
              title: 'Memory sentence',
              detail:
                  'Turn your vocabulary words into one short Uzbek sentence.',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => const MemorySentenceScreen()),
              ),
            ),
          ],
        ),
      );
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 28, color: AppColors.blue),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      AppText(title,
                          maxLines: 1,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      AppText(detail,
                          maxLines: 2,
                          style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 16, color: AppColors.muted),
              ],
            ),
          ),
        ),
      );
}
