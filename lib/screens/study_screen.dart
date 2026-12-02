import 'dart:math';

import 'package:flutter/material.dart';

import '../models/study_models.dart';
import '../services/study_store.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_theme.dart';

enum StudyMode { flashcards, learn, test, match }

class StudyScreen extends StatefulWidget {
  const StudyScreen({super.key, required this.set, required this.mode});
  final StudySet set;
  final StudyMode mode;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  late List<StudyCard> _cards;
  late List<int> _termOrder;
  late List<int> _definitionOrder;
  final Set<int> _seen = <int>{};
  final Set<int> _matched = <int>{};
  final TextEditingController _answerController = TextEditingController();
  int _index = 0;
  int? _selectedOption;
  int? _selectedTerm;
  bool _flipped = false;
  bool _answered = false;
  bool _complete = false;
  bool _lastCorrect = false;
  int _score = 0;

  String get _modeTitle => switch (widget.mode) {
        StudyMode.flashcards => 'Flashcards',
        StudyMode.learn => 'Learn',
        StudyMode.test => 'Test',
        StudyMode.match => 'Match',
      };

  @override
  void initState() {
    super.initState();
    _cards = List<StudyCard>.of(widget.set.cards);
    final indexes = List<int>.generate(_cards.length, (index) => index);
    _termOrder = List<int>.of(indexes)..shuffle(Random());
    _definitionOrder = List<int>.of(indexes)..shuffle(Random());
    if (widget.mode == StudyMode.match && _cards.length > 8) {
      _cards = _cards.take(8).toList();
      _termOrder = List<int>.generate(_cards.length, (index) => index)
        ..shuffle(Random());
      _definitionOrder = List<int>.generate(_cards.length, (index) => index)
        ..shuffle(Random());
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  Future<void> _record(StudyCard card, {bool? known}) async {
    try {
      await StudyStoreProvider.of(context)
          .reviewCard(widget.set, card, known: known);
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content:
                AppText('Progress could not be saved: $error', maxLines: 2)));
    }
  }

  void _flip() {
    setState(() => _flipped = !_flipped);
    if (_flipped &&
        _cards[_index].id != null &&
        _seen.add(_cards[_index].id!)) {
      _record(_cards[_index]);
    }
  }

  Future<void> _answer(bool correct) async {
    if (_answered) return;
    final card = _cards[_index];
    setState(() {
      _answered = true;
      _lastCorrect = correct;
      if (correct) _score++;
    });
    await _record(card, known: correct);
  }

  void _next() {
    if (_index + 1 >= _cards.length) {
      setState(() => _complete = true);
      return;
    }
    setState(() {
      _index++;
      _selectedOption = null;
      _selectedTerm = null;
      _answered = false;
      _flipped = false;
      _answerController.clear();
    });
  }

  void _flashcardResponse(bool known) {
    final card = _cards[_index];
    _record(card, known: known);
    _next();
  }

  String _normalizeWritten(String value) => value
      .toLowerCase()
      .replaceAll(RegExp("[\u02BB\u02BC\u2018\u2019\u0060\u00B4'’‘]"), "'")
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  void _checkWritten() {
    final expected = _normalizeWritten(_cards[_index].definition);
    final actual = _normalizeWritten(_answerController.text);
    _answer(actual.isNotEmpty && actual == expected);
  }

  List<String> _choicesFor(int cardIndex) {
    final correct = _cards[cardIndex].definition;
    final choices = <String>[correct];
    for (var offset = 1; choices.length < min(4, _cards.length); offset++) {
      final candidate = _cards[(cardIndex + offset) % _cards.length].definition;
      if (!choices.contains(candidate)) choices.add(candidate);
    }
    choices.shuffle(Random(cardIndex + 11));
    return choices;
  }

  Future<void> _selectMatchTerm(int cardIndex) async {
    if (_matched.contains(cardIndex)) return;
    setState(() => _selectedTerm = cardIndex);
  }

  Future<void> _selectMatchDefinition(int cardIndex) async {
    if (_matched.contains(cardIndex) || _selectedTerm == null) return;
    if (_selectedTerm == cardIndex) {
      final card = _cards[cardIndex];
      setState(() {
        _matched.add(cardIndex);
        _selectedTerm = null;
        if (_matched.length == _cards.length) _complete = true;
      });
      _score++;
      await _record(card, known: true);
    } else {
      setState(() => _selectedTerm = null);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                AppText('Those cards do not match. Try again.', maxLines: 1)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cards.isEmpty) {
      return AppScaffold(
        title: _modeTitle,
        body: const Center(
            child: AppText('This set has no cards to study.', maxLines: 2)),
      );
    }
    return AppScaffold(
      title: _modeTitle,
      actions: <Widget>[
        IconButton(
            tooltip: 'Restart study',
            onPressed: _restart,
            icon: const Icon(Icons.refresh_rounded)),
      ],
      body: _complete
          ? _CompletionView(
              mode: widget.mode,
              score: _score,
              total: _cards.length,
              onRestart: _restart)
          : switch (widget.mode) {
              StudyMode.flashcards => _buildFlashcards(context),
              StudyMode.learn => _buildQuiz(context, written: false),
              StudyMode.test => _buildQuiz(context, written: _index.isOdd),
              StudyMode.match => _buildMatch(context),
            },
    );
  }

  Widget _buildFlashcards(BuildContext context) {
    final card = _cards[_index];
    final height = MediaQuery.sizeOf(context).height;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
                child: AppText(widget.set.title,
                    maxLines: 1,
                    style: const TextStyle(
                        color: AppColors.muted, fontWeight: FontWeight.w600))),
            AppText('${_index + 1}/${_cards.length}',
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
            value: (_index + 1) / _cards.length,
            minHeight: 5,
            color: AppColors.mint,
            backgroundColor: AppColors.outline),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: _flip,
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity < -100) _flashcardResponse(false);
            if (velocity > 100) _flashcardResponse(true);
          },
          child: Card(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height * .36),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    AppText(_flipped ? 'DEFINITION' : 'TERM',
                        maxLines: 1,
                        style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 20),
                    AppText(
                      _flipped ? card.definition : card.term,
                      maxLines: 60,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 25,
                          height: 1.3,
                          fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 24),
                    const AppText('Tap to flip',
                        maxLines: 1,
                        style: TextStyle(color: AppColors.muted, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
                child: AppButton(
                    label: 'Don’t know',
                    icon: Icons.close_rounded,
                    outlined: true,
                    onPressed: () => _flashcardResponse(false))),
            const SizedBox(width: 12),
            Expanded(
                child: AppButton(
                    label: 'Know',
                    icon: Icons.check_rounded,
                    onPressed: () => _flashcardResponse(true))),
          ],
        ),
        const SizedBox(height: 12),
        Center(
            child: AppText('Swipe left or right to move through the cards',
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 12))),
      ],
    );
  }

  Widget _buildQuiz(BuildContext context, {required bool written}) {
    final card = _cards[_index];
    final choices = written ? const <String>[] : _choicesFor(_index);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
                child: AppText(
                    widget.mode == StudyMode.test
                        ? 'TEST · ${written ? 'WRITTEN' : 'MULTIPLE CHOICE'}'
                        : 'LEARN',
                    maxLines: 1,
                    style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .6))),
            AppText('${_index + 1}/${_cards.length}',
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
            value: _index / _cards.length,
            minHeight: 5,
            color: AppColors.mint,
            backgroundColor: AppColors.outline),
        const SizedBox(height: 26),
        const AppText('What is the definition of…',
            maxLines: 2,
            style: TextStyle(color: AppColors.muted, fontSize: 15)),
        const SizedBox(height: 10),
        AppText(card.term,
            maxLines: 5,
            style: const TextStyle(
                fontSize: 26, fontWeight: FontWeight.w800, height: 1.2)),
        const SizedBox(height: 24),
        if (written)
          TextField(
            controller: _answerController,
            enabled: !_answered,
            minLines: 2,
            maxLines: 5,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _checkWritten(),
            decoration: const InputDecoration(
                labelText: 'Write your answer',
                hintText: 'Type the definition'),
          )
        else
          for (var i = 0; i < choices.length; i++) ...<Widget>[
            _ChoiceButton(
              label: choices[i],
              selected: _selectedOption == i,
              correct: choices[i] == card.definition,
              answered: _answered,
              onTap: _answered
                  ? null
                  : () {
                      setState(() => _selectedOption = i);
                      _answer(choices[i] == card.definition);
                    },
            ),
            const SizedBox(height: 10),
          ],
        if (_answered) ...<Widget>[
          const SizedBox(height: 14),
          Card(
            color: _lastCorrect
                ? const Color(0xFF123E3A)
                : const Color(0xFF4A2737),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: AppText(
                _lastCorrect ? 'Correct' : 'Answer: ${card.definition}',
                maxLines: 5,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _lastCorrect ? AppColors.mint : AppColors.text),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (written && !_answered)
          AppButton(label: 'Check answer', onPressed: _checkWritten)
        else if (_answered)
          AppButton(
              label: _index + 1 == _cards.length ? 'See results' : 'Continue',
              onPressed: _next),
      ],
    );
  }

  Widget _buildMatch(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
                child: AppText(widget.set.title,
                    maxLines: 1,
                    style: const TextStyle(
                        color: AppColors.muted, fontWeight: FontWeight.w600))),
            AppText('${_matched.length}/${_cards.length} matched',
                maxLines: 1,
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 8),
        const AppText('Tap a term, then its matching definition.',
            maxLines: 2, style: TextStyle(color: AppColors.muted)),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = 10.0;
            final width = (constraints.maxWidth - gap) / 2;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: width,
                  child: Column(
                    children: _termOrder
                        .map((index) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _MatchButton(
                                text: _cards[index].term,
                                selected: _selectedTerm == index,
                                matched: _matched.contains(index),
                                onTap: () => _selectMatchTerm(index),
                              ),
                            ))
                        .toList(),
                  ),
                ),
                SizedBox(width: gap),
                SizedBox(
                  width: width,
                  child: Column(
                    children: _definitionOrder
                        .map((index) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _MatchButton(
                                text: _cards[index].definition,
                                selected: false,
                                matched: _matched.contains(index),
                                onTap: () => _selectMatchDefinition(index),
                              ),
                            ))
                        .toList(),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  void _restart() {
    setState(() {
      _index = 0;
      _score = 0;
      _selectedOption = null;
      _selectedTerm = null;
      _flipped = false;
      _answered = false;
      _complete = false;
      _lastCorrect = false;
      _matched.clear();
      _termOrder = List<int>.generate(_cards.length, (index) => index)
        ..shuffle(Random());
      _definitionOrder = List<int>.generate(_cards.length, (index) => index)
        ..shuffle(Random());
      _answerController.clear();
    });
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton(
      {required this.label,
      required this.selected,
      required this.correct,
      required this.answered,
      required this.onTap});
  final String label;
  final bool selected;
  final bool correct;
  final bool answered;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = answered && correct
        ? const Color(0xFF123E3A)
        : answered && selected
            ? const Color(0xFF4A2737)
            : AppColors.card;
    return Card(
      color: color,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          child: Row(
            children: <Widget>[
              Expanded(child: AppText(label, maxLines: 3)),
              if (answered && correct)
                const Icon(Icons.check_circle_rounded, color: AppColors.mint),
              if (answered && selected && !correct)
                const Icon(Icons.cancel_rounded, color: Colors.redAccent),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchButton extends StatelessWidget {
  const _MatchButton(
      {required this.text,
      required this.selected,
      required this.matched,
      required this.onTap});
  final String text;
  final bool selected;
  final bool matched;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: matched ? .4 : 1,
        child: Card(
          color: selected ? AppColors.blue : AppColors.card,
          child: InkWell(
            onTap: matched ? null : onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Center(
                    child: AppText(text,
                        maxLines: 4,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13))),
              ),
            ),
          ),
        ),
      );
}

class _CompletionView extends StatelessWidget {
  const _CompletionView(
      {required this.mode,
      required this.score,
      required this.total,
      required this.onRestart});
  final StudyMode mode;
  final int score;
  final int total;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.celebration_rounded,
                  color: AppColors.yellow, size: 56),
              const SizedBox(height: 18),
              const AppText('Session complete',
                  maxLines: 1,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              AppText(
                  mode == StudyMode.flashcards
                      ? 'You reviewed all $total cards.'
                      : 'You got $score out of $total right.',
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 16)),
              const SizedBox(height: 24),
              AppButton(
                  label: 'Study again',
                  icon: Icons.refresh_rounded,
                  onPressed: onRestart),
            ],
          ),
        ),
      );
}
