import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/study_store.dart';
import '../widgets/app_theme.dart';

class SetEditorScreen extends StatefulWidget {
  const SetEditorScreen({super.key, this.initialSet});
  final StudySet? initialSet;

  @override
  State<SetEditorScreen> createState() => _SetEditorScreenState();
}

class _SetEditorScreenState extends State<SetEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final List<_CardControllers> _cards;
  int? _folderId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _titleController =
        TextEditingController(text: widget.initialSet?.title ?? '');
    _cards = widget.initialSet?.cards
            .map((card) => _CardControllers.fromCard(card))
            .toList() ??
        <_CardControllers>[_CardControllers(), _CardControllers()];
    _folderId = widget.initialSet?.folderId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    for (final card in _cards) {
      card.dispose();
    }
    super.dispose();
  }

  void _addCard() => setState(() => _cards.add(_CardControllers()));

  void _removeCard(int index) {
    if (_cards.length <= 2) return;
    setState(() {
      _cards.removeAt(index).dispose();
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_cards.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: AppText('Add at least two cards.', maxLines: 1)));
      return;
    }
    setState(() => _saving = true);
    try {
      final store = StudyStoreProvider.of(context);
      final saved = await store.saveSet(StudySet(
        id: widget.initialSet?.id,
        title: _titleController.text.trim(),
        folderId: _folderId,
        cards: _cards
            .map((item) => StudyCard(
                  id: item.id,
                  term: item.term.text.trim(),
                  definition: item.definition.text.trim(),
                ))
            .toList(),
      ));
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: AppText('Could not save this set: $error', maxLines: 2)));
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StudyStoreProvider.of(context);
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: AppText(widget.initialSet == null ? 'Create a set' : 'Edit set',
            maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w700)),
        actions: <Widget>[
          TextButton(
            onPressed: _saving ? null : _save,
            child: AppText(_saving ? 'Saving…' : 'Done',
                maxLines: 1,
                style: const TextStyle(
                    color: AppColors.blue, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextFormField(
                  controller: _titleController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Biology: cell structure'),
                  maxLength: 80,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a title.'
                      : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: (_folderId != null &&
                          store.folders.any((f) => f.id == _folderId))
                      ? _folderId
                      : 0,
                  decoration: const InputDecoration(labelText: 'Folder'),
                  items: <DropdownMenuItem<int>>[
                    const DropdownMenuItem<int>(
                        value: 0, child: AppText('No folder', maxLines: 1)),
                    ...store.folders.map((folder) => DropdownMenuItem<int>(
                          value: folder.id,
                          child: AppText(folder.name, maxLines: 1),
                        )),
                  ],
                  onChanged: (value) => setState(() =>
                      _folderId = value == null || value == 0 ? null : value),
                ),
                const SizedBox(height: 24),
                Row(
                  children: <Widget>[
                    const Expanded(
                        child: AppText('Terms and definitions',
                            maxLines: 1,
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w800))),
                    AppText('${_cards.length} cards',
                        maxLines: 1,
                        style: const TextStyle(color: AppColors.muted)),
                  ],
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < _cards.length; i++) ...<Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                  child: AppText('Card ${i + 1}',
                                      maxLines: 1,
                                      style: const TextStyle(
                                          color: AppColors.muted,
                                          fontWeight: FontWeight.w700))),
                              IconButton(
                                tooltip: 'Remove card',
                                onPressed: _cards.length <= 2
                                    ? null
                                    : () => _removeCard(i),
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            ],
                          ),
                          TextFormField(
                            controller: _cards[i].term,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                                labelText: 'Term', hintText: 'Enter a term'),
                            maxLines: 2,
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                    ? 'Enter a term.'
                                    : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _cards[i].definition,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                                labelText: 'Definition',
                                hintText: 'Enter a definition'),
                            maxLines: 3,
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                    ? 'Enter a definition.'
                                    : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                AppButton(
                    label: 'Add card',
                    icon: Icons.add_rounded,
                    onPressed: _addCard,
                    outlined: true),
                const SizedBox(height: 16),
                AppButton(
                    label: _saving ? 'Saving…' : 'Save set',
                    onPressed: _saving ? null : _save),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardControllers {
  _CardControllers()
      : term = TextEditingController(),
        definition = TextEditingController(),
        id = null;

  _CardControllers.fromCard(StudyCard card)
      : id = card.id,
        term = TextEditingController(text: card.term),
        definition = TextEditingController(text: card.definition);

  final int? id;
  final TextEditingController term;
  final TextEditingController definition;

  void dispose() {
    term.dispose();
    definition.dispose();
  }
}
