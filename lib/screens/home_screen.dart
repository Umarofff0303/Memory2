import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_theme.dart';
import 'basic_screens.dart';
import 'set_detail_screen.dart';
import 'set_editor_screen.dart';
import 'study_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _createSet() async {
    await Navigator.push<StudySet>(context,
        MaterialPageRoute<StudySet>(builder: (_) => const SetEditorScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final filtered = store.sets
        .where((set) =>
            set.title.toLowerCase().contains(_query.toLowerCase().trim()))
        .toList();
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      drawer: const AppDrawer(),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 0,
        title: Row(
          children: <Widget>[
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Open menu',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.menu_rounded),
              ),
            ),
            const StudyLogoMark(size: 24),
            const SizedBox(width: 5),
            const AppText('Quizlet',
                maxLines: 1,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5)),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search for study guides',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                  contentPadding: EdgeInsets.symmetric(vertical: 10),
                  isDense: true,
                  filled: true,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Create a set',
              onPressed: _createSet,
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              style: IconButton.styleFrom(backgroundColor: AppColors.blue),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                        builder: (_) => const ProfileScreen())),
                child: const CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(0xFFAC8CFF),
                  child: AppText('B',
                      maxLines: 1,
                      style: TextStyle(
                          fontWeight: FontWeight.w900, color: AppColors.navy)),
                ),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: store.isLoading
            ? const Center(child: CircularProgressIndicator())
            : store.loadError != null
                ? _LoadError(onRetry: store.initialize)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                    children: <Widget>[
                      if (_query.isNotEmpty) ...<Widget>[
                        AppText('Search results',
                            maxLines: 1,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 16),
                        if (filtered.isEmpty)
                          const _EmptyState(
                              icon: Icons.search_off_rounded,
                              title: 'No matching sets',
                              subtitle:
                                  'Try another title or create a new study set.')
                        else
                          for (final set in filtered) ...<Widget>[
                            _RecentSetCard(set: set),
                            const SizedBox(height: 10),
                          ],
                      ] else ...<Widget>[
                        Row(
                          children: <Widget>[
                            const Expanded(
                                child: AppText('Jump back in',
                                    maxLines: 1,
                                    style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w900))),
                            TextButton.icon(
                              onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                      builder: (_) => const LibraryScreen())),
                              icon: const Icon(Icons.arrow_forward_rounded,
                                  size: 18),
                              label: const AppText('Your sets', maxLines: 1),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          _EmptyState(
                            icon: Icons.style_rounded,
                            title: 'Your next study session starts here',
                            subtitle:
                                'Create a set of terms and definitions to begin.',
                            action: AppButton(
                                label: 'Create a set',
                                icon: Icons.add_rounded,
                                onPressed: _createSet),
                          )
                        else
                          SizedBox(
                            height: (screenWidth * 0.62).clamp(220.0, 280.0),
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) =>
                                  _JumpCard(set: filtered[index]),
                            ),
                          ),
                        const SizedBox(height: 28),
                        const AppText('Recents',
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          const _EmptyState(
                              icon: Icons.history_rounded,
                              title: 'No recent sets yet',
                              subtitle:
                                  'Your sets will show up here as you study.')
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final cardWidth = (constraints.maxWidth - 12) / 2;
                              return Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: filtered
                                    .take(6)
                                    .map((set) => SizedBox(
                                          width: cardWidth,
                                          child: _RecentSetCard(set: set),
                                        ))
                                    .toList(),
                              );
                            },
                          ),
                        const SizedBox(height: 28),
                        InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                  builder: (_) => const GroupsScreen())),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                        color: AppColors.blue
                                            .withValues(alpha: .2),
                                        shape: BoxShape.circle),
                                    child: const Icon(Icons.groups_rounded,
                                        color: AppColors.blue, size: 28),
                                  ),
                                  const SizedBox(width: 16),
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        AppText('Study with friends',
                                            maxLines: 1,
                                            style: TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800)),
                                        SizedBox(height: 4),
                                        AppText(
                                            'Create a shared study space on this device.',
                                            maxLines: 2,
                                            style: TextStyle(
                                                color: AppColors.muted)),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.arrow_forward_rounded,
                                      color: AppColors.muted),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
      ),
    );
  }
}

class _JumpCard extends StatelessWidget {
  const _JumpCard({required this.set});
  final StudySet set;

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    final reviewed = store.reviewedCount(set);
    final total = set.cards.length;
    final ratio = total == 0 ? 0.0 : (reviewed / total).clamp(0.0, 1.0);
    return SizedBox(
      width: MediaQuery.sizeOf(context).width * .76,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) => SetDetailScreen(set: set))),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(Icons.style_rounded, color: AppColors.yellow),
                    const SizedBox(width: 8),
                    Expanded(
                        child: AppText('$total cards',
                            maxLines: 1,
                            style: const TextStyle(
                                color: AppColors.muted,
                                fontWeight: FontWeight.w600))),
                  ],
                ),
                const SizedBox(height: 12),
                AppText(set.title,
                    maxLines: 1,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                AppText(
                    reviewed >= total && total > 0
                        ? 'All cards reviewed'
                        : '$reviewed/$total cards',
                    maxLines: 1,
                    style: const TextStyle(color: AppColors.muted)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      color: AppColors.mint,
                      backgroundColor: AppColors.outline),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: AppButton(
                    label: 'Continue studying',
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                            builder: (_) => StudyScreen(
                                set: set, mode: StudyMode.flashcards))),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RecentSetCard extends StatelessWidget {
  const _RecentSetCard({required this.set});
  final StudySet set;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.push(context,
            MaterialPageRoute<void>(builder: (_) => SetDetailScreen(set: set))),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Icon(Icons.style_rounded,
                  color: AppColors.yellow, size: 21),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    AppText(set.title,
                        maxLines: 1,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    AppText('${set.cards.length} cards · by you',
                        maxLines: 1,
                        style: const TextStyle(
                            color: AppColors.muted, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(
      {required this.icon,
      required this.title,
      required this.subtitle,
      this.action});
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
          child: Column(
            children: <Widget>[
              Icon(icon, color: AppColors.muted, size: 34),
              const SizedBox(height: 12),
              AppText(title,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              AppText(subtitle,
                  maxLines: 3,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted)),
              if (action != null) ...<Widget>[
                const SizedBox(height: 16),
                action!
              ],
            ],
          ),
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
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
              const SizedBox(height: 12),
              const AppText('Your local library could not be opened.',
                  maxLines: 2, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              AppButton(label: 'Try again', onPressed: onRetry),
            ],
          ),
        ),
      );
}
