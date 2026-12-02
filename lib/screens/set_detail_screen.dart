import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';
import 'blast_game_screen.dart';
import 'set_editor_screen.dart';
import 'study_screen.dart';

class SetDetailScreen extends StatelessWidget {
  const SetDetailScreen({super.key, required this.set});
  final StudySet set;

  Future<void> _edit(BuildContext context, StudySet target) async {
    await Navigator.push<StudySet>(
      context,
      MaterialPageRoute<StudySet>(
        builder: (_) => SetEditorScreen(initialSet: target),
      ),
    );
  }

  Future<void> _delete(BuildContext context, StudySet target) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Delete this set?', maxLines: 1),
        content: const AppText(
          'This removes the set and its saved progress from this device.',
          maxLines: 3,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const AppText('Cancel', maxLines: 1),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const AppText(
              'Delete',
              maxLines: 1,
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await StudyStoreProvider.of(context).deleteSet(target);
        if (target.id != null) {
          try {
            await BlastProgressDatabase.instance.deleteSet(target.id!);
          } catch (_) {
            // Ignore when native SQLite plugin is unavailable.
          }
        }
        if (context.mounted) Navigator.pop(context);
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: AppText('Could not delete this set: $error')),
          );
      }
    }
  }

  Future<void> _chooseFolder(BuildContext context, StudySet target) async {
    final store = StudyStoreProvider.of(context);
    final value = await showModalBottomSheet<int?>(
      context: context,
      backgroundColor: AppColors.card,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const AppText(
              'Add to folder',
              maxLines: 1,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.folder_off_rounded),
              title: const AppText('No folder', maxLines: 1),
              onTap: () => Navigator.pop(context, -1),
            ),
            for (final folder in store.folders)
              ListTile(
                leading: const Icon(
                  Icons.folder_rounded,
                  color: AppColors.yellow,
                ),
                title: AppText(folder.name, maxLines: 1),
                onTap: () => Navigator.pop(context, folder.id),
              ),
            if (store.folders.isEmpty)
              const Padding(
                padding: EdgeInsets.all(12),
                child: AppText(
                  'Create a folder in Your folders first.',
                  maxLines: 2,
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
          ],
        ),
      ),
    );
    if (value != null && context.mounted) {
      try {
        await store.putInFolder(target, value == -1 ? null : value);
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: AppText('Could not update the folder: $error')),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final currentSet =
        store.sets.where((item) => item.id == set.id).firstOrNull ?? set;
    final reviewed = store.reviewedCount(currentSet);
    final count = currentSet.cards.length;
    final ratio = count == 0 ? 0.0 : (reviewed / count).clamp(0.0, 1.0);
    return AppScaffold(
      title: currentSet.title,
      actions: <Widget>[
        IconButton(
          tooltip: 'Add to folder',
          onPressed: () => _chooseFolder(context, currentSet),
          icon: const Icon(Icons.folder_open_rounded),
        ),
        SetMenuButton(
          set: currentSet,
          onEdit: () => _edit(context, currentSet),
          onDelete: () => _delete(context, currentSet),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppText(
                    '$count cards · by you',
                    maxLines: 1,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  AppText(
                    reviewed >= count && count > 0
                        ? 'All cards reviewed'
                        : '$reviewed/$count cards reviewed',
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    color: AppColors.mint,
                    backgroundColor: AppColors.outline,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _ModeTile(
            icon: Icons.style_rounded,
            title: 'Flashcards',
            subtitle: 'Flip through your terms',
            color: AppColors.blue,
            onTap: () => _start(context, StudyMode.flashcards),
          ),
          const SizedBox(height: 10),
          _ModeTile(
            icon: Icons.psychology_alt_rounded,
            title: 'Learn',
            subtitle: 'Practice until you know every card',
            color: AppColors.mint,
            onTap: () => _start(context, StudyMode.learn),
          ),
          const SizedBox(height: 10),
          _ModeTile(
            icon: Icons.fact_check_rounded,
            title: 'Test',
            subtitle: 'Multiple choice and written questions',
            color: AppColors.yellow,
            onTap: () => _start(context, StudyMode.test),
          ),
          const SizedBox(height: 10),
          _ModeTile(
            icon: Icons.sports_esports_rounded,
            title: 'Match',
            subtitle: 'Pair every term with its definition',
            color: const Color(0xFFCB86FF),
            onTap: () => _start(context, StudyMode.match),
          ),
          const SizedBox(height: 10),
          _ModeTile(
            icon: Icons.rocket_launch_rounded,
            title: 'Blast',
            subtitle: 'Shoot the asteroid with the matching definition',
            color: AppColors.mint,
            onTap: () => _startBlast(context, currentSet),
          ),
          const SizedBox(height: 10),
          const SizedBox(height: 24),
          const AppText(
            'Cards in this set',
            maxLines: 1,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          for (final card in currentSet.cards) ...<Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppText(
                      card.term,
                      maxLines: 80,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1),
                    ),
                    AppText(
                      card.definition,
                      maxLines: 80,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 4),
          AppButton(
            label: 'Edit set',
            icon: Icons.edit_rounded,
            onPressed: () => _edit(context, currentSet),
            outlined: true,
          ),
        ],
      ),
    );
  }

  void _start(BuildContext context, StudyMode mode) {
    final currentSet =
        StudyStoreProvider.of(context).sets
            .where((item) => item.id == set.id)
            .firstOrNull ??
        set;
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StudyScreen(set: currentSet, mode: mode),
      ),
    );
  }

  Future<void> _startBlast(BuildContext context, StudySet currentSet) async {
    final storage = BlastProgressDatabase.instance;
    final setId = currentSet.id;
    BlastProgress progress = const BlastProgress();
    try {
      if (setId != null) progress = await storage.load(setId);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText('Blast progress could not be loaded: $error'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    navigator.push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BlastGameScreen(
          set: currentSet,
          progress: progress,
          onProgressChanged: setId == null
              ? null
              : (value) => storage.save(setId, value),
          onBackToSet: () => navigator.pop(),
          onModeSelected: (mode) {
            final selected = mode == 'flashcards'
                ? StudyMode.flashcards
                : StudyMode.test;
            navigator.pop();
            navigator.push<void>(
              MaterialPageRoute<void>(
                builder: (_) => StudyScreen(set: currentSet, mode: selected),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Icon(icon, color: color, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  AppText(
                    title,
                    maxLines: 1,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  AppText(
                    subtitle,
                    maxLines: 1,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: AppColors.muted,
            ),
          ],
        ),
      ),
    ),
  );
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
