import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../screens/basic_screens.dart';
import '../screens/ai_tools_screen.dart';
import '../screens/folders_screen.dart';
import '../screens/home_screen.dart';
import '../screens/study_screen.dart';
import '../services/study_store.dart';
import 'app_logo.dart';
import 'app_theme.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final folders = StudyStoreProvider.of(context).folders;
    return Drawer(
      backgroundColor: AppColors.navy,
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: <Widget>[
            Row(
              children: <Widget>[
                const StudyLogoMark(size: 30),
                const SizedBox(width: 10),
                const Expanded(
                  child: AppText('Quizlet',
                      maxLines: 1,
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: 'Close menu',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _DrawerItem(
                icon: Icons.home_rounded,
                label: 'Home',
                onTap: () => _open(context, const HomeScreen())),
            _DrawerItem(
                icon: Icons.collections_bookmark_rounded,
                label: 'Your library',
                onTap: () => _open(context, const LibraryScreen())),
            _DrawerItem(
                icon: Icons.groups_rounded,
                label: 'Study groups',
                onTap: () => _open(context, const GroupsScreen())),
            _DrawerItem(
                icon: Icons.notifications_rounded,
                label: 'Notifications',
                onTap: () => _open(context, const NotificationsScreen())),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 24, 12, 8),
              child: AppText('START HERE',
                  maxLines: 1,
                  style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2)),
            ),
            _DrawerItem(
                icon: Icons.style_rounded,
                label: 'Flashcards',
                onTap: () => _open(context,
                    const LibraryScreen(startMode: StudyMode.flashcards))),
            _DrawerItem(
                icon: Icons.sports_esports_rounded,
                label: 'Games',
                onTap: () => _open(
                    context, const LibraryScreen(startMode: StudyMode.match))),
            _DrawerItem(
                icon: Icons.lightbulb_rounded,
                label: 'Expert Solutions',
                onTap: () => _open(context, const ExpertSolutionsScreen())),
            _DrawerItem(
                icon: Icons.auto_awesome_rounded,
                label: 'AI study',
                onTap: () => _open(context, const AiToolsScreen())),
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 24, 12, 8),
              child: AppText('YOUR FOLDERS',
                  maxLines: 1,
                  style: TextStyle(
                      color: AppColors.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2)),
            ),
            _DrawerItem(
                icon: Icons.folder_open_rounded,
                label: 'All folders',
                onTap: () => _open(context, const FoldersScreen())),
            for (final folder in folders)
              _DrawerItem(
                icon: Icons.folder_rounded,
                label: folder.name,
                onTap: () =>
                    _open(context, FolderContentsScreen(folder: folder)),
              ),
            _DrawerItem(
                icon: Icons.add_rounded,
                label: 'New folder',
                onTap: () =>
                    _open(context, const FoldersScreen(createOnOpen: true))),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        minVerticalPadding: 6,
        minLeadingWidth: 36,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: Icon(icon, color: AppColors.muted),
        title: AppText(label,
            maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w600)),
        onTap: onTap,
      );
}

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const <Widget>[],
    this.floatingActionButton,
    this.showDrawer = true,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final Widget? floatingActionButton;
  final bool showDrawer;

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: true,
        drawer: showDrawer ? const AppDrawer() : null,
        appBar: AppBar(
          leading: showDrawer
              ? Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Open menu',
                    icon: const Icon(Icons.menu_rounded),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                )
              : null,
          titleSpacing: 0,
          title: AppText(title,
              maxLines: 1,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          actions: actions,
        ),
        floatingActionButton: floatingActionButton,
        body: SafeArea(child: body),
      );
}

class SetMenuButton extends StatelessWidget {
  const SetMenuButton(
      {super.key,
      required this.set,
      required this.onEdit,
      required this.onDelete});
  final StudySet set;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'Set options',
        onSelected: (value) {
          if (value == 'edit') onEdit();
          if (value == 'delete') onDelete();
        },
        itemBuilder: (_) => const <PopupMenuEntry<String>>[
          PopupMenuItem<String>(
              value: 'edit', child: AppText('Edit set', maxLines: 1)),
          PopupMenuItem<String>(
              value: 'delete', child: AppText('Delete set', maxLines: 1)),
        ],
        icon: const Icon(Icons.more_horiz_rounded),
      );
}
