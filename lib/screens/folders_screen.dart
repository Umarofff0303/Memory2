import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';
import 'set_detail_screen.dart';

class FoldersScreen extends StatefulWidget {
  const FoldersScreen({super.key, this.createOnOpen = false});
  final bool createOnOpen;

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> {
  bool _prompted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.createOnOpen && !_prompted) {
      _prompted = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _createFolder(context));
    }
  }

  Future<void> _createFolder(BuildContext context) async {
    final name = await showTextPromptDialog(
      context,
      title: 'New folder',
      labelText: 'Folder name',
      confirmLabel: 'Create',
    );
    if (!context.mounted || name == null) return;
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: AppText('Enter a folder name.', maxLines: 1)));
      return;
    }
    try {
      await StudyStoreProvider.of(context).createFolder(name);
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                AppText('Could not create the folder: $error', maxLines: 2)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final folders = store.folders;
    return AppScaffold(
      title: 'Your folders',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createFolder(context),
        icon: const Icon(Icons.create_new_folder_rounded),
        label: const AppText('New folder', maxLines: 1),
      ),
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : store.loadError != null
              ? _ErrorRetry(onRetry: store.initialize)
              : folders.isEmpty
                  ? _EmptyFolders(onCreate: () => _createFolder(context))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: folders.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final folder = folders[index];
                        final count = store.sets
                            .where((set) => set.folderId == folder.id)
                            .length;
                        return Card(
                          child: ListTile(
                            minVerticalPadding: 12,
                            leading: const Icon(Icons.folder_rounded,
                                color: AppColors.yellow, size: 28),
                            title: AppText(folder.name,
                                maxLines: 1,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            subtitle: AppText(
                                '$count ${count == 1 ? 'set' : 'sets'}',
                                maxLines: 1,
                                style: const TextStyle(color: AppColors.muted)),
                            trailing: const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16),
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                    builder: (_) =>
                                        FolderContentsScreen(folder: folder))),
                          ),
                        );
                      },
                    ),
    );
  }
}

class FolderContentsScreen extends StatelessWidget {
  const FolderContentsScreen({super.key, required this.folder});
  final StudyFolder folder;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const AppText('Delete folder?', maxLines: 1),
        content: const AppText('Sets in this folder will stay in Your library.',
            maxLines: 2),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const AppText('Cancel', maxLines: 1)),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const AppText('Delete', maxLines: 1)),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await StudyStoreProvider.of(context).deleteFolder(folder);
        if (context.mounted) Navigator.pop(context);
      } catch (error) {
        if (context.mounted)
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content:
                  AppText('Could not delete folder: $error', maxLines: 2)));
      }
    }
  }

  Future<void> _editContents(BuildContext context) async {
    final store = StudyStoreProvider.of(context);
    if (store.sets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: AppText('Create a study set first.', maxLines: 1)));
      return;
    }
    final selected = store.sets
        .where((set) => set.folderId == folder.id)
        .map((set) => set.id!)
        .toSet();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navy,
      builder: (sheetContext) => SafeArea(
        child: StatefulBuilder(
          builder: (context, setSheetState) => Padding(
            padding: EdgeInsets.fromLTRB(
                16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Expanded(
                          child: AppText('Choose sets',
                              maxLines: 1,
                              style: TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.w800))),
                      IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close_rounded)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: store.sets
                          .map((set) => CheckboxListTile(
                                value: selected.contains(set.id),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                title: AppText(set.title, maxLines: 1),
                                subtitle: AppText('${set.cards.length} cards',
                                    maxLines: 1),
                                onChanged: (checked) => setSheetState(() {
                                  if (checked == true) {
                                    selected.add(set.id!);
                                  } else {
                                    selected.remove(set.id);
                                  }
                                }),
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppButton(
                    label: 'Save folder',
                    onPressed: () async {
                      try {
                        for (final set in List<StudySet>.of(store.sets)) {
                          if (selected.contains(set.id)) {
                            if (set.folderId != folder.id)
                              await store.putInFolder(set, folder.id);
                          } else if (set.folderId == folder.id) {
                            await store.putInFolder(set, null);
                          }
                        }
                        if (context.mounted) Navigator.pop(sheetContext);
                      } catch (error) {
                        if (context.mounted)
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: AppText(
                                  'Could not update folder sets: $error',
                                  maxLines: 2)));
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final sets = store.sets.where((set) => set.folderId == folder.id).toList();
    return AppScaffold(
      title: folder.name,
      actions: <Widget>[
        IconButton(
            tooltip: 'Add or remove sets',
            onPressed: () => _editContents(context),
            icon: const Icon(Icons.add_to_photos_rounded)),
        IconButton(
            tooltip: 'Delete folder',
            onPressed: () => _delete(context),
            icon: const Icon(Icons.delete_outline_rounded)),
      ],
      body: store.isLoading
          ? const Center(child: CircularProgressIndicator())
          : store.loadError != null
              ? _ErrorRetry(onRetry: store.initialize)
              : sets.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.folder_open_rounded,
                                color: AppColors.muted, size: 38),
                            const SizedBox(height: 12),
                            const AppText('This folder is empty.',
                                maxLines: 1,
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 12),
                            AppButton(
                                label: 'Add sets',
                                onPressed: () => _editContents(context)),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: sets.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final set = sets[index];
                        return Card(
                          child: ListTile(
                            leading: const Icon(Icons.style_rounded,
                                color: AppColors.yellow),
                            title: AppText(set.title,
                                maxLines: 1,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                            subtitle: AppText(
                                '${set.cards.length} cards · by you',
                                maxLines: 1),
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                    builder: (_) => SetDetailScreen(set: set))),
                          ),
                        );
                      },
                    ),
    );
  }
}

class _EmptyFolders extends StatelessWidget {
  const _EmptyFolders({required this.onCreate});
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.folder_open_rounded,
                  color: AppColors.yellow, size: 40),
              const SizedBox(height: 12),
              const AppText('Keep your sets organized',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const AppText('Create a folder and add related study sets.',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 18),
              AppButton(
                  label: 'New folder',
                  icon: Icons.create_new_folder_rounded,
                  onPressed: onCreate),
            ],
          ),
        ),
      );
}

class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const AppText('Could not load your local data.',
                  maxLines: 2, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              AppButton(label: 'Try again', onPressed: onRetry),
            ],
          ),
        ),
      );
}
