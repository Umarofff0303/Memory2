import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';
import 'ai_tools_screen.dart';
import 'blast_game_screen.dart';
import 'folders_screen.dart';
import 'set_detail_screen.dart';
import 'set_editor_screen.dart';
import 'settings_screen.dart';
import 'study_screen.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key, this.startMode});
  final StudyMode? startMode;

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    return AppScaffold(
      title: 'Your library',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<StudySet>(
                builder: (_) => const SetEditorScreen())),
        icon: const Icon(Icons.add_rounded),
        label: const AppText('Create a set', maxLines: 1),
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : store.loadError != null
              ? _BasicError(onRetry: store.initialize)
              : store.sets.isEmpty
                  ? _EmptyLibrary(
                      onCreate: () => Navigator.push(
                          context,
                          MaterialPageRoute<StudySet>(
                              builder: (_) => const SetEditorScreen())))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: store.sets.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final set = store.sets[index];
                        final reviewed = store.reviewedCount(set);
                        return Card(
                          child: ListTile(
                            minVerticalPadding: 12,
                            leading: const Icon(Icons.style_rounded,
                                color: AppColors.yellow),
                            title: AppText(set.title,
                                maxLines: 1,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            subtitle: AppText(
                                '$reviewed/${set.cards.length} cards · by you',
                                maxLines: 1,
                                style: const TextStyle(color: AppColors.muted)),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16),
                            onTap: () {
                              if (startMode == null) {
                                Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                        builder: (_) =>
                                            SetDetailScreen(set: set)));
                              } else {
                                Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                        builder: (_) => StudyScreen(
                                            set: set, mode: startMode!)));
                              }
                            },
                          ),
                        );
                      },
                    ),
    );
  }
}

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final name = await showTextPromptDialog(
      context,
      title: 'Create a study group',
      labelText: 'Group name',
      confirmLabel: 'Create',
    );
    if (!context.mounted || name == null) return;
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: AppText('Enter a group name.', maxLines: 1)));
      return;
    }
    try {
      await StudyStoreProvider.of(context).createGroup(name);
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: AppText('Could not save the group: $error', maxLines: 2)));
    }
  }

  Future<void> _delete(BuildContext context, int id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Remove this group?', maxLines: 1),
        content:
            AppText('“$name” will be removed from this device.', maxLines: 2),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const AppText('Cancel', maxLines: 1)),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Remove', maxLines: 1)),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await StudyStoreProvider.of(context).deleteGroup(id);
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content:
                  AppText('Could not remove the group: $error', maxLines: 2)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    return AppScaffold(
      title: 'Study groups',
      actions: <Widget>[
        IconButton(
            tooltip: 'Create group',
            onPressed: () => _create(context),
            icon: const Icon(Icons.add_rounded))
      ],
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : store.loadError != null
              ? _BasicError(onRetry: store.initialize)
              : store.groups.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.groups_rounded,
                                color: AppColors.blue, size: 44),
                            const SizedBox(height: 14),
                            const AppText('Study together',
                                maxLines: 1,
                                style: TextStyle(
                                    fontSize: 20, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            const AppText(
                                'Create a group to organize a shared study session on this device.',
                                maxLines: 3,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.muted)),
                            const SizedBox(height: 18),
                            AppButton(
                                label: 'Create a group',
                                icon: Icons.add_rounded,
                                onPressed: () => _create(context)),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: store.groups.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final group = store.groups[index];
                        final name = group['name'] as String;
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.groups_rounded,
                                color: AppColors.blue),
                            title: AppText(name,
                                maxLines: 1,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            subtitle: const AppText('Saved on this device',
                                maxLines: 1,
                                style: TextStyle(color: AppColors.muted)),
                            trailing: IconButton(
                                tooltip: 'Remove group',
                                onPressed: () =>
                                    _delete(context, group['id'] as int, name),
                                icon: const Icon(Icons.delete_outline_rounded)),
                          ),
                        );
                      },
                    ),
    );
  }
}

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
        title: 'Notifications',
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.notifications_none_rounded,
                    color: AppColors.muted, size: 48),
                const SizedBox(height: 14),
                const AppText('You’re all caught up',
                    maxLines: 1,
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                const AppText('There are no new notifications on this device.',
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted)),
              ],
            ),
          ),
        ),
      );
}

class ExpertSolutionsScreen extends StatelessWidget {
  const ExpertSolutionsScreen({super.key});

  @override
  Widget build(BuildContext context) => AppScaffold(
        title: 'Expert Solutions',
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            const AppText('Study smarter',
                maxLines: 1,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const AppText(
                'A few proven ways to get more from each study session.',
                maxLines: 2,
                style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 18),
            const _TipCard(
                number: '01',
                title: 'Recall before you reveal',
                detail:
                    'Look at the term and try to say the definition from memory before flipping the card.'),
            const SizedBox(height: 12),
            const _TipCard(
                number: '02',
                title: 'Space your reviews',
                detail:
                    'Return to difficult cards after a short break, then review them again later in the day.'),
            const SizedBox(height: 12),
            const _TipCard(
                number: '03',
                title: 'Mix up the order',
                detail:
                    'Practice with Learn or Match so you remember each idea instead of its position in the set.'),
            const SizedBox(height: 22),
            AppButton(
                label: 'Browse your sets',
                icon: Icons.collections_bookmark_rounded,
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const LibraryScreen()))),
          ],
        ),
      );
}

class _TipCard extends StatelessWidget {
  const _TipCard(
      {required this.number, required this.title, required this.detail});
  final String number;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              AppText(number,
                  maxLines: 1,
                  style: const TextStyle(
                      color: AppColors.yellow,
                      fontWeight: FontWeight.w900,
                      fontSize: 18)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppText(title,
                        maxLines: 1,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    AppText(detail,
                        maxLines: 4,
                        style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _clear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Delete all local data?', maxLines: 1),
        content: const AppText(
            'All study sets, folders, groups, and progress on this device will be removed.',
            maxLines: 4),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const AppText('Cancel', maxLines: 1)),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Delete all',
                  maxLines: 1, style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await StudyStoreProvider.of(context).clearAll();
        try {
          await BlastProgressDatabase.instance.clearAll();
        } catch (_) {
          // Ignore when native SQLite plugin is unavailable (e.g. widget tests).
        }
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: AppText('Local study data deleted.', maxLines: 1)));
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content:
                  AppText('Could not clear local data: $error', maxLines: 2)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final totalCards =
        store.sets.fold<int>(0, (sum, set) => sum + set.cards.length);
    return AppScaffold(
      title: 'Profile',
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: <Widget>[
                  const CircleAvatar(
                      radius: 34,
                      backgroundColor: Color(0xFFAC8CFF),
                      child: AppText('B',
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: AppColors.navy))),
                  const SizedBox(height: 12),
                  const AppText('Your study space',
                      maxLines: 1,
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  const AppText('Everything stays on this device.',
                      maxLines: 1, style: TextStyle(color: AppColors.muted)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                  child:
                      _StatCard(value: '${store.sets.length}', label: 'Sets')),
              const SizedBox(width: 10),
              Expanded(child: _StatCard(value: '$totalCards', label: 'Cards')),
              const SizedBox(width: 10),
              Expanded(
                  child: _StatCard(
                      value: '${store.folders.length}', label: 'Folders')),
            ],
          ),
          const SizedBox(height: 18),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.collections_bookmark_rounded,
                      color: AppColors.blue),
                  title: const AppText('Your library', maxLines: 1),
                  trailing:
                      const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => const LibraryScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading:
                      const Icon(Icons.folder_rounded, color: AppColors.yellow),
                  title: const AppText('Your folders', maxLines: 1),
                  trailing:
                      const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) => const FoldersScreen())),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_rounded,
                      color: AppColors.blue),
                  title: const AppText('AI study tools', maxLines: 1),
                  trailing:
                      const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const AiToolsScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_rounded,
                      color: AppColors.muted),
                  title: const AppText('Settings', maxLines: 1),
                  trailing:
                      const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const SettingsScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: Colors.redAccent),
                  title: const AppText('Clear local data', maxLines: 1),
                  onTap: () => _clear(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          child: Column(
            children: <Widget>[
              AppText(value,
                  maxLines: 1,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              AppText(label,
                  maxLines: 1,
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ],
          ),
        ),
      );
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.style_rounded,
                  color: AppColors.yellow, size: 44),
              const SizedBox(height: 12),
              const AppText('No study sets yet',
                  maxLines: 1,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const AppText('Create a set to start learning offline.',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 18),
              AppButton(
                  label: 'Create a set',
                  icon: Icons.add_rounded,
                  onPressed: onCreate),
            ],
          ),
        ),
      );
}

class _BasicError extends StatelessWidget {
  const _BasicError({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline_rounded,
                  color: Colors.redAccent, size: 34),
              const SizedBox(height: 10),
              const AppText('Could not load the local library.',
                  maxLines: 2, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              AppButton(label: 'Try again', onPressed: onRetry),
            ],
          ),
        ),
      );
}
