import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/study_models.dart';

class BlastGameScreen extends StatefulWidget {
  const BlastGameScreen({
    super.key,
    required this.set,
    this.progress = const BlastProgress(),
    this.onProgressChanged,
    this.onBackToSet,
    this.onModeSelected,
  });

  final StudySet set;
  final BlastProgress progress;
  final Future<void> Function(BlastProgress)? onProgressChanged;
  final VoidCallback? onBackToSet;
  final ValueChanged<String>? onModeSelected;

  @override
  State<BlastGameScreen> createState() => _BlastGameScreenState();
}

class _BlastGameScreenState extends State<BlastGameScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const _navy = Color(0xFF080D25);
  static const _mint = Color(0xFF74F0A5);
  final _random = math.Random();
  final _objects = <_Asteroid>[];
  final _stars = <Offset>[];
  final _shots = <_Shot>[];
  final _bursts = <_Burst>[];
  final _missed = <String>[];
  final _frame = ValueNotifier<int>(0);
  late final Ticker _ticker;
  late final List<StudyCard> _cards;
  late List<StudyCard> _order;
  Future<void> _saves = Future<void>.value();
  BlastProgress _saved = const BlastProgress();
  Size _field = Size.zero;
  Duration _lastTick = Duration.zero;
  String? _feedback;
  double _elapsed = 0, _time = 0, _slowUntil = 0, _roundTime = 60;
  int _round = 0, _remaining = 60, _score = 0, _correct = 0;
  int _attempts = 0, _streak = 0, _lives = 3;
  bool _sound = true, _paused = false, _ended = false, _savedEnd = false;

  StudyCard? get _term => _round < _order.length ? _order[_round] : null;
  int get _level => 1 + _correct ~/ 10;
  double get _diameter => _field.width == 0
      ? 96
      : math.max(96.0, math.min(_field.width * .28, 150.0)).toDouble();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _saved = widget.progress;
    _cards = widget.set.cards
        .where(
          (card) =>
              card.term.trim().isNotEmpty && card.definition.trim().isNotEmpty,
        )
        .toList();
    _order = List<StudyCard>.of(_cards)..shuffle(_random);
    _stars.addAll(
      List<Offset>.generate(
        78,
        (_) => Offset(_random.nextDouble(), _random.nextDouble()),
      ),
    );
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _pause();
    }
  }

  void _layout(Size size) {
    if (!mounted || size == _field) return;
    setState(() {
      _field = size;
      if (_cards.length >= 4 && _objects.isEmpty && !_ended) {
        _spawn();
        _run();
      }
    });
  }

  void _run() {
    if (mounted && !_ended && !_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _pause() {
    if (_paused || _ended) return;
    setState(() => _paused = true);
    if (_ticker.isActive) _ticker.stop(canceled: false);
  }

  void _resume() {
    if (!_paused || _ended) return;
    setState(() => _paused = false);
    _run();
  }

  void _tick(Duration elapsed) {
    if (_paused || _ended || _objects.isEmpty) return;
    final dt =
        (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    if (dt <= 0) return;
    _time += dt;
    _elapsed += dt;
    final speed = 2.4 + math.min(10, _level - 1) * .25;
    final factor = _time < _slowUntil ? .45 : 1.0;
    final ship = Offset(_field.width / 2, _field.height - 48);
    final impactY = ship.dy - _diameter / 2 - 24;
    for (final a in _objects) {
      if (!a.removed) {
        a.center = Offset(
          a.center.dx,
          math.min(impactY, a.center.dy + speed * factor * dt).toDouble(),
        );
      }
    }
    _separate();
    _shots.removeWhere((item) => _time - item.time > .18);
    _bursts.removeWhere((item) => _time - item.time > .58);
    if (_objects.any((a) => !a.removed && a.center.dy >= impactY)) {
      _missRound();
      return;
    }
    if (_elapsed >= _roundTime) {
      _missRound();
      return;
    }
    final seconds = (_roundTime - _elapsed).ceil().clamp(0, 999).toInt();
    if (seconds != _remaining) setState(() => _remaining = seconds);
    _frame.value++;
  }

  (double, double) _laneBounds(int lane) {
    final radius = _diameter / 2, mid = _field.width / 2;
    return lane == 0
        ? (radius + 8, mid - radius - 8)
        : (mid + radius + 8, _field.width - radius - 8);
  }

  void _spawn() {
    final term = _term;
    if (term == null || _field.isEmpty) return;
    final termDef = term.definition.trim().toLowerCase();
    final seenDefs = <String>{termDef};
    final uniqueDistractors = <StudyCard>[];
    final duplicateDistractors = <StudyCard>[];
    for (final card in _cards) {
      if (identical(card, term)) continue;
      final normDef = card.definition.trim().toLowerCase();
      if (seenDefs.add(normDef)) {
        uniqueDistractors.add(card);
      } else {
        duplicateDistractors.add(card);
      }
    }
    uniqueDistractors.shuffle(_random);
    duplicateDistractors.shuffle(_random);
    final distractors = <StudyCard>[
      ...uniqueDistractors,
      ...duplicateDistractors,
    ];
    final choices = <StudyCard>[term, ...distractors.take(3)]..shuffle(_random);
    final r = _diameter / 2, shipY = _field.height - 48, gap = _diameter + 18;
    final lowerLimit = shipY - r - 28;
    final top = math.max(r + 5, math.min(r + 12, lowerLimit - gap)).toDouble();
    final effectiveGap = math
        .min(
          gap,
          math.max(_diameter + 2, lowerLimit - top),
        )
        .toDouble();
    final slots = <Offset>[
      Offset(_field.width * .25, top),
      Offset(_field.width * .75, top),
      Offset(_field.width * .25, top + effectiveGap),
      Offset(_field.width * .75, top + effectiveGap),
    ];
    _objects
      ..clear()
      ..addAll(
        List<_Asteroid>.generate(4, (i) {
          final lane = i.isEven ? 0 : 1, bounds = _laneBounds(i.isEven ? 0 : 1);
          final point = slots[i].translate(
            _random.nextDouble() * 8 - 4,
            _random.nextDouble() * 4 - 2,
          );
          return _Asteroid(
            choices[i].definition,
            identical(choices[i], term),
            lane,
            Offset(point.dx.clamp(bounds.$1, bounds.$2).toDouble(), point.dy),
            List<Offset>.generate(
              5,
              (_) => Offset(
                _random.nextDouble() * 1.1 - .55,
                _random.nextDouble() * 1.1 - .55,
              ),
            ),
          );
        }),
      );
    _elapsed = 0;
    _remaining = _roundTime.round();
  }

  void _separate() {
    final minimum = _diameter + 3, radius = _diameter / 2;
    final maxY = _field.height - 48 - radius - 24;
    for (var i = 0; i < _objects.length; i++) {
      for (var j = i + 1; j < _objects.length; j++) {
        final a = _objects[i], b = _objects[j];
        if (a.removed || b.removed) continue;
        final d = (b.center - a.center).distance;
        if (d >= minimum) continue;
        final push = minimum - d;
        if (a.center.dy - radius > 2) {
          a.center = Offset(
            a.center.dx,
            math.max(radius + 2, a.center.dy - push).toDouble(),
          );
        } else {
          b.center = Offset(
            b.center.dx,
            math.min(maxY, b.center.dy + push).toDouble(),
          );
        }
      }
    }
  }

  void _shoot(Offset point) {
    if (_paused || _ended) return;
    for (final a in _objects.reversed) {
      if (a.removed || (a.center - point).distance > _diameter / 2) continue;
      _shots.add(
        _Shot(Offset(_field.width / 2, _field.height - 48), a.center, _time),
      );
      if (_sound) SystemSound.play(SystemSoundType.click);
      if (a.correct) {
        _correctHit(a);
      } else if (!a.wrong) {
        _wrongHit(a);
      }
      _frame.value++;
      return;
    }
  }

  void _correctHit(_Asteroid a) {
    final term = _term;
    if (term == null) return;
    a.removed = true;
    _bursts.add(_Burst(a.center, _time));
    _attempts++;
    _correct++;
    _streak++;
    _score += _time < _slowUntil ? 20 : 10;
    _feedback = '✓ ${term.definition}';
    if (_streak == 5) {
      _streak = 0;
      _slowUntil = _time + 6;
    }
    _persist();
    if (_sound) HapticFeedback.selectionClick();
    _nextRound();
    setState(() {});
  }

  void _wrongHit(_Asteroid a) {
    a.wrong = true;
    a.wrongAt = _time;
    _attempts++;
    _streak = 0;
    _lives--;
    _feedback =
        'Incorrect — shield lost. ${_term?.definition ?? 'Try another asteroid.'}';
    _persist();
    if (_lives == 0) {
      if (_term case final term?) _addMissed(term.term);
      _finish();
    } else {
      setState(() {});
    }
  }

  void _missRound() {
    final term = _term;
    if (term == null || _ended) return;
    _attempts++;
    _addMissed(term.term);
    _streak = 0;
    _lives--;
    _feedback = 'Round missed: ${term.definition}';
    _persist();
    if (_lives == 0) {
      _finish();
    } else {
      _nextRound();
      setState(() {});
    }
  }

  void _addMissed(String term) {
    if (!_missed.contains(term)) _missed.add(term);
  }

  void _nextRound() {
    _round++;
    if (_round >= _order.length) {
      _finish();
    } else {
      _spawn();
    }
  }

  void _persist({bool end = false}) {
    if (_savedEnd) return;
    final updated = BlastProgress(
      bestScore: math.max(_saved.bestScore, _score).toInt(),
      totalCorrect: _saved.totalCorrect + _correct,
      totalAttempts: _saved.totalAttempts + _attempts,
      gamesPlayed: _saved.gamesPlayed + (end ? 1 : 0),
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _saves = _saves.then((_) async {
      await widget.onProgressChanged?.call(updated);
    }).catchError((Object _) {});
    if (end) {
      _savedEnd = true;
      _saved = updated;
    }
  }

  void _finish() {
    if (_ended) return;
    _persist(end: true);
    if (_ticker.isActive) _ticker.stop(canceled: false);
    setState(() {
      _ended = true;
      _paused = false;
    });
  }

  Future<void> _settings() async {
    final wasPaused = _paused;
    _pause();
    var seconds = _roundTime.round();
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Game settings'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('Round timer: $seconds seconds'),
              Slider(
                value: seconds.toDouble(),
                min: 15,
                max: 120,
                divisions: 21,
                onChanged: (value) => update(() => seconds = value.round()),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, seconds),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (selected != null) {
      setState(() {
        _roundTime = selected.toDouble();
        _elapsed = 0;
        _remaining = selected;
      });
    }
    if (!wasPaused) _resume();
  }

  Future<void> _close() async {
    final wasPaused = _paused;
    _pause();
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave this game?'),
        content: const Text('Your score and answers so far are saved.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep playing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (leave == true) {
      _ticker.stop(canceled: false);
      widget.onBackToSet?.call();
      if (widget.onBackToSet == null) Navigator.of(context).maybePop();
    } else if (!wasPaused) {
      _resume();
    }
  }

  void _again() {
    setState(() {
      _order = List<StudyCard>.of(_cards)..shuffle(_random);
      _round = _score = _correct = _attempts = _streak = 0;
      _lives = 3;
      _elapsed = _time = _slowUntil = 0;
      _remaining = _roundTime.round();
      _ended = _paused = _savedEnd = false;
      _feedback = null;
      _missed.clear();
      _objects.clear();
      _bursts.clear();
      _shots.clear();
      if (!_field.isEmpty) _spawn();
    });
    _run();
  }

  void _back() {
    widget.onBackToSet?.call();
    if (widget.onBackToSet == null) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_cards.length < 4) return _fewCards();
    if (_ended) return _results();
    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _topBar(),
            _prompt(),
            Expanded(child: _playField()),
            _hud(),
          ],
        ),
      ),
    );
  }

  Widget _topBar() => SizedBox(
        height: 54,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Row(
            children: <Widget>[
              PopupMenuButton<String>(
                tooltip: 'Switch game mode',
                onSelected: (value) {
                  if (value != 'blast') widget.onModeSelected?.call(value);
                },
                itemBuilder: (_) => const <PopupMenuEntry<String>>[
                  PopupMenuItem(value: 'blast', child: Text('Blast')),
                  PopupMenuItem(value: 'flashcards', child: Text('Flashcards')),
                  PopupMenuItem(value: 'quiz', child: Text('Quick quiz')),
                ],
                child: const SizedBox(
                  width: 78,
                  height: 48,
                  child: Row(
                    children: <Widget>[
                      Icon(Icons.sports_esports_rounded,
                          color: _mint, size: 20),
                      SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          'Blast',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Icon(Icons.keyboard_arrow_down_rounded, size: 17),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  widget.set.title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              _icon(
                _sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                _sound ? 'Mute sound' : 'Turn sound on',
                () => setState(() => _sound = !_sound),
              ),
              _icon(Icons.settings_rounded, 'Settings', _settings),
              _icon(Icons.close_rounded, 'Close game', _close),
            ],
          ),
        ),
      );

  Widget _icon(IconData icon, String tooltip, VoidCallback onPressed) =>
      SizedBox(
        width: 48,
        height: 48,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 21),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        ),
      );

  Widget _prompt() {
    final width = MediaQuery.sizeOf(context).width - 36;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 7, 18, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            height: 66,
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: width,
                child: Text(
                  _term?.term ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 30,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (_elapsed / _roundTime).clamp(0.0, 1.0).toDouble(),
              minHeight: 3,
              backgroundColor: Colors.white12,
              valueColor: const AlwaysStoppedAnimation<Color>(_mint),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$_remaining',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 36,
            width: double.infinity,
            child: _feedback == null
                ? null
                : Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF152348),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: SingleChildScrollView(
                      child: Text(
                        _feedback!,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _playField() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = Size(constraints.maxWidth, constraints.maxHeight);
            if (size != _field)
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => _layout(size));
            return ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) => _shoot(details.localPosition),
                    child: CustomPaint(
                      painter: _Painter(this, Directionality.of(context)),
                      isComplex: true,
                    ),
                  ),
                  if (_paused)
                    ColoredBox(
                      color: const Color(0xBB080D25),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(Icons.pause_circle_filled_rounded,
                                size: 54),
                            const SizedBox(height: 8),
                            const Text('Paused',
                                style: TextStyle(fontSize: 20)),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _resume,
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Resume'),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      );

  Widget _hud() => Container(
        padding: const EdgeInsets.fromLTRB(16, 9, 16, 12),
        decoration: const BoxDecoration(
          color: Color(0xFF0D1431),
          border: Border(top: BorderSide(color: Colors.white10)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Lvl $_level',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                  Text(
                    '$_score / 50',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: (_correct % 10) / 10,
                      minHeight: 5,
                      backgroundColor: Colors.white12,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Color(0xFF3BC5E8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(
                3,
                (i) => Icon(
                  i < _lives ? Icons.shield_rounded : Icons.shield_outlined,
                  color: i < _lives ? const Color(0xFF52D9EF) : Colors.white24,
                  size: 17,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    _time < _slowUntil ? 'BONUS' : 'Streak $_streak',
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFFCE91FF)),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List<Widget>.generate(
                      5,
                      (i) => Expanded(
                        child: Container(
                          height: 8,
                          margin: EdgeInsets.only(right: i == 4 ? 0 : 4),
                          decoration: BoxDecoration(
                            color: i < _streak
                                ? const Color(0xFFB46DFF)
                                : Colors.white12,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _fewCards() => Scaffold(
        backgroundColor: _navy,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.rocket_launch_rounded,
                      size: 52, color: _mint),
                  const SizedBox(height: 16),
                  const Text(
                    'Blast needs at least 4 cards',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add four terms with definitions to “${widget.set.title}”.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                      onPressed: _back, child: const Text('Back to set')),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _results() {
    final accuracy = _attempts == 0 ? 0 : (_correct / _attempts * 100).round();
    Widget stat(String label, String value) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF111A3A),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: <Widget>[
                Text(
                  value,
                  style: const TextStyle(
                      fontSize: 21, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: const TextStyle(fontSize: 11, color: Colors.white60),
                ),
              ],
            ),
          ),
        );
    return Scaffold(
      backgroundColor: _navy,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    Icons.auto_awesome_rounded,
                    size: 52,
                    color: _mint,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Mission complete',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: <Widget>[
                      stat('Score', '$_score'),
                      stat('Accuracy', '$accuracy%'),
                      stat('Correct', '$_correct'),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 180),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111A3A),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Terms missed (${_missed.length})',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: _missed.isEmpty
                              ? const Align(
                                  alignment: Alignment.topLeft,
                                  child: Text(
                                    'None — great flying!',
                                    style: TextStyle(color: Colors.white60),
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: _missed.length,
                                  itemBuilder: (_, i) => Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 3,
                                    ),
                                    child: Text('• ${_missed[i]}'),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _again,
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text('Play again'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _back,
                      child: const Text('Back to set'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Asteroid {
  _Asteroid(
    this.definition,
    this.correct,
    this.lane,
    this.center,
    this.craters,
  );
  final String definition;
  final bool correct;
  final int lane;
  final List<Offset> craters;
  Offset center;
  bool wrong = false, removed = false;
  double wrongAt = 0;
}

class _Shot {
  const _Shot(this.start, this.end, this.time);
  final Offset start, end;
  final double time;
}

class _Burst {
  const _Burst(this.center, this.time);
  final Offset center;
  final double time;
}

class _Painter extends CustomPainter {
  _Painter(this.state, this.textDirection) : super(repaint: state._frame);
  final _BlastGameScreenState state;
  final TextDirection textDirection;

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
        if (state._paused || state._ended)
          return const <CustomPainterSemantics>[];
        return state._objects
            .where((a) => !a.removed)
            .map(
              (a) => CustomPainterSemantics(
                key: ObjectKey(a),
                rect: Rect.fromCircle(
                  center: a.center,
                  radius: state._diameter / 2,
                ),
                properties: SemanticsProperties(
                  label: a.wrong
                      ? 'Incorrect answer: ${a.definition}'
                      : a.definition,
                  hint: 'Tap to shoot this answer',
                  button: true,
                  textDirection: textDirection,
                  onTap: () => state._shoot(a.center),
                ),
              ),
            )
            .toList();
      };

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF10183A), Color(0xFF080D25)],
        ).createShader(rect),
    );
    for (var i = 0; i < state._stars.length; i++) {
      final s = state._stars[i];
      canvas.drawCircle(
        Offset(s.dx * size.width, s.dy * size.height),
        i % 9 == 0 ? 1.3 : .75,
        Paint()..color = Colors.white.withOpacity(i % 4 == 0 ? .62 : .3),
      );
    }
    for (final shot in state._shots) {
      final alpha =
          (1 - (state._time - shot.time) / .18).clamp(0.0, 1.0).toDouble();
      canvas.drawLine(
        shot.start,
        shot.end,
        Paint()
          ..color = _BlastGameScreenState._mint.withOpacity(alpha)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
    }
    for (var i = 0; i < state._objects.length; i++) {
      final a = state._objects[i];
      if (!a.removed) _asteroid(canvas, a, i);
    }
    for (final burst in state._bursts) {
      final p = ((state._time - burst.time) / .58).clamp(0.0, 1.0).toDouble();
      canvas.drawCircle(
        burst.center,
        10 + p * state._diameter * .6,
        Paint()
          ..color = const Color(0xFFFFCE72).withOpacity((1 - p) * .9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * (1 - p) + .5,
      );
    }
    _ship(canvas, Offset(size.width / 2, size.height - 48));
  }

  void _asteroid(Canvas canvas, _Asteroid a, int index) {
    final r = state._diameter / 2;
    var center = a.center;
    if (a.wrong && state._time - a.wrongAt < .55) {
      final p = 1 - (state._time - a.wrongAt) / .55;
      center = center.translate(math.sin(state._time * 72) * p * 5, 0);
    }
    final bounds = Rect.fromCircle(center: center, radius: r);
    final colors = a.wrong
        ? const <Color>[Color(0xFFBA5578), Color(0xFF4C294F)]
        : index.isEven
            ? const <Color>[Color(0xFF6887EF), Color(0xFF343C88)]
            : const <Color>[Color(0xFF9A72EF), Color(0xFF4B3C93)];
    canvas.drawCircle(
      center.translate(0, 4),
      r,
      Paint()..color = const Color(0x66000000),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.48),
          radius: 1.1,
          colors: colors,
        ).createShader(bounds),
    );
    canvas.drawCircle(
      center,
      r - 1,
      Paint()
        ..color = a.wrong ? const Color(0xFFFF9CAB) : const Color(0x99BFD0FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    for (var i = 0; i < a.craters.length; i++) {
      final o = a.craters[i],
          point = center + Offset(o.dx * r * .95, o.dy * r * .95),
          cr = r * (i == 0 ? .12 : .075);
      canvas.drawCircle(
        point.translate(0, 1.5),
        cr,
        Paint()..color = const Color(0x44080D25),
      );
      canvas.drawCircle(
        point,
        cr,
        Paint()..color = Colors.white.withOpacity(.12),
      );
    }
    TextPainter? text;
    for (var font = 15.0; font >= 9; font -= 1) {
      final candidate = TextPainter(
        text: TextSpan(
          text: a.definition,
          style: TextStyle(
            color: a.wrong ? const Color(0xFFFFD8E0) : Colors.white,
            fontSize: font,
            height: 1.12,
            fontWeight: FontWeight.w700,
            shadows: const <Shadow>[
              Shadow(color: Color(0x99070B20), blurRadius: 3),
            ],
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 4,
        ellipsis: '…',
      )..layout(maxWidth: state._diameter - 25);
      text = candidate;
      if (candidate.height <= state._diameter - 24) break;
    }
    if (text != null) {
      canvas.save();
      canvas.clipPath(Path()..addOval(bounds.deflate(8)));
      text.paint(
        canvas,
        Offset(center.dx - text.width / 2, center.dy - text.height / 2),
      );
      canvas.restore();
    }
  }

  void _ship(Canvas canvas, Offset p) {
    canvas.drawCircle(
      p,
      48,
      Paint()
        ..shader = const RadialGradient(
          colors: <Color>[Color(0x5574F0A5), Color(0x0074F0A5)],
        ).createShader(Rect.fromCircle(center: p, radius: 48)),
    );
    final fins = Path()
      ..moveTo(p.dx - 16, p.dy + 3)
      ..lineTo(p.dx - 31, p.dy + 18)
      ..lineTo(p.dx - 25, p.dy - 2)
      ..close()
      ..moveTo(p.dx + 16, p.dy + 3)
      ..lineTo(p.dx + 31, p.dy + 18)
      ..lineTo(p.dx + 25, p.dy - 2)
      ..close();
    canvas.drawPath(fins, Paint()..color = const Color(0xFF278F72));
    canvas.drawOval(
      Rect.fromCenter(center: p.translate(0, 3), width: 45, height: 47),
      Paint()..color = const Color(0xFF51D999),
    );
    canvas.drawCircle(
      p.translate(0, -2),
      16,
      Paint()..color = const Color(0xFF17395B),
    );
    canvas.drawCircle(
      p.translate(0, -4),
      12,
      Paint()..color = const Color(0xFFB8F6E2),
    );
    final avatar = TextPainter(
      text: const TextSpan(
        text: 'B',
        style: TextStyle(
          color: Color(0xFF17395B),
          fontWeight: FontWeight.w900,
          fontSize: 14,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    avatar.paint(
      canvas,
      p.translate(-avatar.width / 2, -avatar.height / 2 - 4),
    );
    final flame = Path()
      ..moveTo(p.dx - 8, p.dy + 23)
      ..quadraticBezierTo(p.dx, p.dy + 43, p.dx + 8, p.dy + 23)
      ..close();
    canvas.drawPath(flame, Paint()..color = const Color(0xFFFFB85C));
  }

  @override
  bool shouldRepaint(covariant _Painter old) => state != old.state;

  @override
  bool shouldRebuildSemantics(covariant _Painter old) => true;
}

class BlastProgressDatabase {
  BlastProgressDatabase._();
  static final instance = BlastProgressDatabase._();
  Database? _db;
  Future<Database>? _opening;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    return _opening ??= _openDatabase();
  }

  Future<Database> _openDatabase() async {
    try {
      final db = await openDatabase(
        p.join(await getDatabasesPath(), 'study_space_blast.db'),
        version: 1,
        onCreate: (db, version) => db.execute('''
        CREATE TABLE blast_progress (
          setId INTEGER PRIMARY KEY,
          bestScore INTEGER NOT NULL DEFAULT 0,
          totalCorrect INTEGER NOT NULL DEFAULT 0,
          totalAttempts INTEGER NOT NULL DEFAULT 0,
          gamesPlayed INTEGER NOT NULL DEFAULT 0,
          updatedAt INTEGER NOT NULL DEFAULT 0
        )
      '''),
      );
      _db = db;
      return db;
    } finally {
      _opening = null;
    }
  }

  Future<void> deleteSet(int setId) async {
    await (await database).delete(
      'blast_progress',
      where: 'setId = ?',
      whereArgs: <Object>[setId],
    );
  }

  Future<void> clearAll() async {
    await (await database).delete('blast_progress');
  }

  Future<BlastProgress> load(int setId) async {
    final rows = await (await database).query(
      'blast_progress',
      where: 'setId = ?',
      whereArgs: <Object>[setId],
      limit: 1,
    );
    return BlastProgress.fromRow(rows.isEmpty ? null : rows.first);
  }

  Future<void> save(int setId, BlastProgress progress) async {
    await (await database).insert(
        'blast_progress',
        <String, Object>{
          'setId': setId,
          'bestScore': progress.bestScore,
          'totalCorrect': progress.totalCorrect,
          'totalAttempts': progress.totalAttempts,
          'gamesPlayed': progress.gamesPlayed,
          'updatedAt': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace);
  }
}
