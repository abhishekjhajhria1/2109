/// The one sentence a screen has, in Bricolage, and how it changes
/// (ADR-0191): word by word, never a cut.
///
/// When the core's sentence changes - a row is ticked, now moves on - the
/// words both sentences share slide from where they were to where they are
/// now; the words that leave rise a little and fade; the new words rise into
/// place after them. Shared words are found by the longest common
/// subsequence, as the drawing does; when the two sentences share less than
/// two-fifths of their words they are different sentences, and all of the
/// old leaves before the new arrives.
///
/// Only `Transform` and `Opacity` move - no layout runs during it. Under
/// Reduce Motion the old sentence fades out and the new fades in.
library;

import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion.dart' show reduced;
import 'tokens.dart';
import 'type.dart';

/// The sentence, rewriting itself when [text] changes.
class SayLine extends StatefulWidget {
  const SayLine(this.text, {super.key, this.width});

  final String text;

  /// Bricolage's width axis, when not the default.
  final double? width;

  @override
  State<SayLine> createState() => _SayLineState();
}

class _Ghost {
  _Ghost(this.word, this.at, this.delay);

  final String word;
  final Offset at;
  final int delay;
}

class _SayLineState extends State<SayLine> with SingleTickerProviderStateMixin {
  late List<String> _words = _split(widget.text);
  late List<GlobalKey> _keys = _keysFor(_words);
  final GlobalKey _box = GlobalKey();

  /// Runs once per rewrite, over [_total] milliseconds.
  late final AnimationController _t;

  /// For each new word: where it came from (an old word's place, as an
  /// offset from where it is now), or null for a word that arrives.
  List<Offset?> _from = const <Offset?>[];

  /// For each new word that arrives, its order among the arrivals.
  List<int> _arrival = const <int>[];

  /// The words that left, drawn where they were while they fade.
  List<_Ghost> _gone = const <_Ghost>[];

  /// For each old word kept: its index in the new sentence.
  Map<int, int> _kept = const <int, int>{};

  int _tMove = 0;
  int _tIn = 0;
  int _total = 1;
  bool _fadeOnly = false;

  /// The old sentence, once there has been a rewrite.
  String? _wasText;

  static List<String> _split(String s) =>
      s.split(RegExp(r'\s+')).where((String w) => w.isNotEmpty).toList();

  static List<GlobalKey> _keysFor(List<String> words) => <GlobalKey>[
    for (final String _ in words) GlobalKey(),
  ];

  @override
  void initState() {
    super.initState();
    _t = AnimationController(vsync: this, value: 1);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  Offset? _place(GlobalKey key) {
    final RenderObject? box = _box.currentContext?.findRenderObject();
    final RenderObject? word = key.currentContext?.findRenderObject();
    if (box is! RenderBox || word is! RenderBox || !word.hasSize) return null;
    return word.localToGlobal(Offset.zero, ancestor: box);
  }

  @override
  void didUpdateWidget(SayLine old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    // The old words' places, while the old layout still stands.
    final List<Offset> was = <Offset>[
      for (final GlobalKey k in _keys) _place(k) ?? Offset.zero,
    ];
    _wasText = old.text;
    final List<String> before = _words;
    _words = _split(widget.text);
    _keys = _keysFor(_words);
    _fadeOnly = reduced(context);
    if (_fadeOnly) {
      _from = List<Offset?>.filled(_words.length, null);
      _arrival = List<int>.generate(_words.length, (int i) => 0);
      _gone = <_Ghost>[];
      _kept = const <int, int>{};
      _tMove = 0;
      _tIn = 70;
      _total = 180;
      _gone = <_Ghost>[
        for (int i = 0; i < before.length; i++) _Ghost(before[i], was[i], 0),
      ];
      _t.duration = Duration(milliseconds: _total);
      _t.forward(from: 0);
      return;
    }
    List<(int, int)> pairs = _lcs(before, _words);
    if (pairs.length < math.min(before.length, _words.length) * 0.4) {
      pairs = const <(int, int)>[];
    }
    _kept = <int, int>{for (final (int a, int b) in pairs) a: b};
    final Map<int, int> keptNew = <int, int>{
      for (final (int a, int b) in pairs) b: a,
    };
    final int leaving = before.length - _kept.length;
    const int out = PaperMs.sayOut;
    const int move = PaperMs.sayMove;
    const int inn = PaperMs.sayIn;
    const int st = PaperMs.sayStagger;
    _tMove = leaving > 0 ? (out * 0.55).round() : 0;
    _tIn = (leaving > 0 ? out + (leaving * st * 0.5).round() : 0) + 30;
    int k = 0;
    _gone = <_Ghost>[
      for (int i = 0; i < before.length; i++)
        if (!_kept.containsKey(i))
          _Ghost(before[i], was[i], ((k++) * st * 0.5).round()),
    ];
    k = 0;
    final List<int> arrival = List<int>.filled(_words.length, 0);
    for (int j = 0; j < _words.length; j++) {
      if (!keptNew.containsKey(j)) arrival[j] = k++;
    }
    _arrival = arrival;
    _from = <Offset?>[
      for (int j = 0; j < _words.length; j++)
        keptNew.containsKey(j) ? Offset.zero : null,
    ];
    _total = math.max(_tMove + move, _tIn + k * st + inn);
    _t.duration = Duration(milliseconds: _total);
    _t.value = 0;
    // Where the kept words are now is known after this frame's layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final List<Offset?> from = <Offset?>[
        for (int j = 0; j < _words.length; j++)
          if (keptNew[j] case final int i)
            was[i] - (_place(_keys[j]) ?? was[i])
          else
            null,
      ];
      setState(() => _from = from);
      _t.forward(from: 0);
    });
  }

  /// Longest common subsequence of two word lists, as index pairs.
  static List<(int, int)> _lcs(List<String> a, List<String> b) {
    final List<List<int>> n = List<List<int>>.generate(
      a.length + 1,
      (_) => List<int>.filled(b.length + 1, 0),
    );
    for (int i = a.length - 1; i >= 0; i--) {
      for (int j = b.length - 1; j >= 0; j--) {
        n[i][j] = a[i] == b[j]
            ? n[i + 1][j + 1] + 1
            : math.max(n[i + 1][j], n[i][j + 1]);
      }
    }
    final List<(int, int)> out = <(int, int)>[];
    int i = 0, j = 0;
    while (i < a.length && j < b.length) {
      if (a[i] == b[j]) {
        out.add((i, j));
        i++;
        j++;
      } else if (n[i + 1][j] >= n[i][j + 1]) {
        i++;
      } else {
        j++;
      }
    }
    return out;
  }

  static double _ease(double t) => Curves.easeOutCubic.transform(t);

  /// 0 to 1 over [ms] milliseconds starting at [delay], at time [now].
  static double _span(double now, int delay, int ms) =>
      ((now - delay) / ms).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final TextStyle style = PaperType.say(
      context,
      width: widget.width,
    ).copyWith(color: Paper.of(context).ink);
    final double em = MediaQuery.textScalerOf(
      context,
    ).scale(style.fontSize ?? PaperSize.say);
    return Semantics(
      label: widget.text,
      liveRegion: true,
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: _t,
        builder: (BuildContext context, Widget? _) {
          final double now = _t.value * _total;
          final bool running = _t.isAnimating || _t.value < 1;
          return Stack(
            key: _box,
            clipBehavior: Clip.none,
            children: <Widget>[
              Wrap(
                children: <Widget>[
                  for (int j = 0; j < _words.length; j++)
                    _word(context, j, style, em, now, running),
                ],
              ),
              if (running)
                for (final _Ghost g in _gone)
                  Positioned(
                    left: g.at.dx,
                    top: g.at.dy,
                    child: IgnorePointer(
                      child: Builder(
                        builder: (BuildContext context) {
                          final double t = _fadeOnly
                              ? _span(now, 0, 70)
                              : _ease(_span(now, g.delay, PaperMs.sayOut));
                          return Opacity(
                            opacity: 1 - t,
                            child: Transform.translate(
                              offset: Offset(0, _fadeOnly ? 0 : -0.26 * em * t),
                              child: Text(
                                '${g.word} ',
                                style: style,
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }

  Widget _word(
    BuildContext context,
    int j,
    TextStyle style,
    double em,
    double now,
    bool running,
  ) {
    final bool last = j == _words.length - 1;
    Widget w = Text(
      last ? _words[j] : '${_words[j]} ',
      key: _keys[j],
      style: style,
      maxLines: 1,
      softWrap: false,
    );
    if (!running || _wasText == null) return w;
    final Offset? from = j < _from.length ? _from[j] : null;
    if (_fadeOnly) {
      return Opacity(opacity: _span(now, _tIn, 110), child: w);
    }
    if (from != null) {
      final double t = _ease(_span(now, _tMove, PaperMs.sayMove));
      w = Transform.translate(offset: from * (1 - t), child: w);
    } else {
      final int order = j < _arrival.length ? _arrival[j] : 0;
      final double t = _ease(
        _span(now, _tIn + order * PaperMs.sayStagger, PaperMs.sayIn),
      );
      w = Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 0.4 * em * (1 - t)),
          child: w,
        ),
      );
    }
    return w;
  }
}
