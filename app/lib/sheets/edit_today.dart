/// Edit Today (ADR-0195): the reader's own Today, grown out of Today's foot
/// or out of a section's name held down.
///
/// Three things, every word of the list the core's:
///
/// - **the four setups** - Student, Work, Learner, Just the day. A tap
///   writes that setup with its own sections, which the core sends with it,
///   so the phone keeps no copy of a preset;
/// - **the sections on Today**, in the reader's order: hold one by its grip
///   and drag it, untick it, or turn it between a tile and rows (ADR-0195
///   §6) with the word beside its tick. *Back to the setup* stands above
///   them once the list or a look differs from the setup's own;
/// - **the sections not on Today**, in the core's order, each with the line
///   saying what it is: tick one and it joins the end of the list.
///
/// Every change writes the whole list again (`setToday`), and the sheet
/// redraws from the core's next answer: it holds no list of its own. The
/// date, the sentence, the timeline and *Needs you* are not here, because
/// they are not the reader's to remove (ADR-0195 §3).
library;

import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/view.dart';
import '../design/feel.dart';
import '../design/motion.dart' show reduced;
import '../design/paper/kit.dart';
import '../design/paper/tokens.dart';
import '../design/paper/type.dart';
import '../shell/grow.dart';

/// Writes a Today: the setup, the sections on in order, and which of them
/// are tiles. The core's in the app; a test's own in a test.
typedef TodayWrite =
    void Function(String setup, List<String> sections, List<String> tiles);

/// Opens Edit Today grown out of [origin], the tapped thing's own context.
void showEditToday(BuildContext origin) {
  showGrown(
    origin,
    title: 'Edit Today',
    body: (BuildContext _) => const EditTodaySheet(),
  );
}

/// The sheet's body.
class EditTodaySheet extends StatelessWidget {
  const EditTodaySheet({super.key, this.composition, this.write});

  /// What to draw, in place of the core's answer, in a test.
  final CompositionView? composition;

  /// The op, in place of the core, in a test.
  final TodayWrite? write;

  /// Writes the choice and plays [felt] once the core has it; a refusal is
  /// felt as a refusal and nothing else (ADR-0197).
  void _write(
    BuildContext context,
    String setup,
    List<String> sections,
    List<String> tiles, {
    required VoidCallback felt,
  }) {
    final TodayWrite? given = write;
    if (given != null) {
      given(setup, sections, tiles);
      felt();
      return;
    }
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    try {
      host.act((Brain b) => b.setToday(setup, sections, tiles, DateTime.now()));
    } on BrainError {
      Feel.refused();
      return;
    }
    felt();
  }

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final CompositionView view =
        composition ??
        CoreHost.maybeOf(context)?.composition ??
        CompositionView.none;
    final List<SectionChoice> on = <SectionChoice>[
      for (final SectionChoice s in view.sections)
        if (s.on) s,
    ];
    final List<SectionChoice> off = <SectionChoice>[
      for (final SectionChoice s in view.sections)
        if (!s.on) s,
    ];
    final List<String> order = view.on;
    final List<String> tiles = view.tiles;
    SetupChoice? current;
    for (final SetupChoice s in view.setups) {
      if (s.key == view.setup) current = s;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (view.said.isNotEmpty)
          Text(view.said, style: PaperType.small.copyWith(color: p.inkSoft)),
        const SizedBox(height: 14),
        Semantics(
          container: true,
          label: 'Setups',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final SetupChoice s in view.setups)
                Semantics(
                  selected: s.key == view.setup,
                  button: true,
                  child: s.key == view.setup
                      ? InkButton(
                          label: s.name,
                          onTap: view.changed
                              ? () {
                                  _write(
                                    context,
                                    s.key,
                                    s.sections,
                                    s.tiles,
                                    felt: Feel.step,
                                  );
                                }
                              : null,
                        )
                      : QuietButton(
                          label: s.name,
                          onTap: () {
                            _write(
                              context,
                              s.key,
                              s.sections,
                              s.tiles,
                              felt: Feel.step,
                            );
                          },
                        ),
                ),
            ],
          ),
        ),
        if (view.changed && current != null) ...<Widget>[
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: const Offset(-12, 0),
              child: WordButton(
                label: 'Back to the setup',
                onTap: () {
                  _write(
                    context,
                    current!.key,
                    current.sections,
                    current.tiles,
                    felt: Feel.step,
                  );
                },
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        PaperLabel('On Today', gutter: 0),
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            'After the day, in this order. Tap Tile or Row to change how one '
            'looks. The day itself and Needs you always stay.',
            style: PaperType.small.copyWith(color: p.inkFaint),
          ),
        ),
        if (on.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Nothing after the day. Tick a section below to add it.',
              style: PaperType.small.copyWith(color: p.inkSoft),
            ),
          )
        else
          ReorderableList(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: on.length,
            proxyDecorator: (Widget child, int index, Animation<double> lift) =>
                _Lifted(lift: lift, child: child),
            onReorderStart: (int _) => Feel.step(),
            onReorderItem: (int from, int to) {
              final List<String> moved = List<String>.of(order);
              final String key = moved.removeAt(from);
              moved.insert(to, key);
              _write(context, view.setup, moved, tiles, felt: Feel.step);
            },
            itemBuilder: (BuildContext c, int i) => _SectionRow(
              key: ValueKey<String>(on[i].key),
              choice: on[i],
              index: i,
              onTick: () {
                _write(
                  context,
                  view.setup,
                  <String>[
                    for (final String k in order)
                      if (k != on[i].key) k,
                  ],
                  <String>[
                    for (final String k in tiles)
                      if (k != on[i].key) k,
                  ],
                  felt: () => Feel.toggle(false),
                );
              },
              // A tile or rows: the same list, the one section's look
              // turned over.
              onLook: () {
                final String key = on[i].key;
                _write(context, view.setup, order, <String>[
                  for (final String k in order)
                    if (k == key ? !on[i].tile : tiles.contains(k)) k,
                ], felt: Feel.step);
              },
            ),
          ),
        if (off.isNotEmpty) ...<Widget>[
          const SizedBox(height: 22),
          PaperLabel('Not on Today', gutter: 0),
          for (final SectionChoice s in off)
            _SectionRow(
              key: ValueKey<String>('off-${s.key}'),
              choice: s,
              // It joins in the look the core gives it.
              onTick: () {
                _write(
                  context,
                  view.setup,
                  <String>[...order, s.key],
                  <String>[...tiles, if (s.tile) s.key],
                  felt: () => Feel.toggle(true),
                );
              },
            ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

/// One section: its name, what it is, and its tick. A section on Today has
/// a grip at its start, held to drag; one off has none.
class _SectionRow extends StatelessWidget {
  const _SectionRow({
    super.key,
    required this.choice,
    required this.onTick,
    this.index,
    this.onLook,
  });

  final SectionChoice choice;
  final VoidCallback onTick;

  /// Its place in the list on Today, or null for a section off it.
  final int? index;

  /// Turns it between a tile and rows; null for a section off Today, whose
  /// look waits until it is on.
  final VoidCallback? onLook;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final int? at = index;
    // Room above and below, so a line that wraps beside the look word
    // never meets the row's edge.
    final Widget words = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              choice.name,
              style: PaperType.body.copyWith(
                color: p.ink,
                fontWeight: FontWeight.w500,
                fontVariations: const <FontVariation>[
                  FontVariation('wght', 500),
                ],
              ),
            ),
            if (choice.about.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(
                  choice.about,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PaperType.small.copyWith(color: p.inkFaint),
                ),
              ),
          ],
        ),
      ),
    );

    // **One node for the section, for a screen reader**: the name and its
    // line, checked when it is on, and a tap that turns it over. The list
    // adds its own *move up* and *move down* to a row on Today, so the grip
    // says nothing of its own; the look is a button of its own beside it.
    final Widget said = MergeSemantics(
      child: Semantics(
        checked: choice.on,
        onTapHint: choice.on ? 'take it off Today' : 'add it to Today',
        onTap: onTick,
        label: choice.about.isEmpty
            ? choice.name
            : '${choice.name}, ${choice.about}',
        child: words,
      ),
    );
    final VoidCallback? look = onLook;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.ground,
        border: Border(bottom: BorderSide(color: p.hairline)),
      ),
      // The whole row takes the tap, as a list of switches does; the grip
      // only starts a drag, which a tap never does, and the look word is
      // its own button.
      child: PaperPress(
        fill: true,
        button: false,
        onTap: onTick,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Row(
            children: <Widget>[
              if (at != null)
                ReorderableDragStartListener(
                  key: ValueKey<String>('grip-${choice.key}'),
                  index: at,
                  child: ExcludeSemantics(
                    child: SizedBox(
                      width: 44,
                      height: 52,
                      child: Center(child: _Grip(color: p.inkFaint)),
                    ),
                  ),
                )
              else
                const SizedBox(width: 12),
              Expanded(child: said),
              if (look != null)
                _LookWord(
                  key: ValueKey<String>('look-${choice.key}'),
                  tile: choice.tile,
                  name: choice.name,
                  onTap: look,
                ),
              // The row says on or off as its checked state; the tick is
              // its picture, and a tap on it is the row's tap.
              ExcludeSemantics(
                child: PenTick(done: choice.on, onTap: onTick, label: ''),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How a section on Today looks, as one word that turns it over: *Tile* or
/// *Row*. Outlined and small, because it is the second thing on the row.
class _LookWord extends StatelessWidget {
  const _LookWord({
    super.key,
    required this.tile,
    required this.name,
    required this.onTap,
  });

  final bool tile;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    return Semantics(
      button: true,
      label: tile ? '$name shows as a tile' : '$name shows as rows',
      onTapHint: tile ? 'show it as rows' : 'show it as a tile',
      onTap: onTap,
      excludeSemantics: true,
      child: PaperPress(
        squish: true,
        button: false,
        onTap: onTap,
        // 48 by 48 at the least, whatever the word's width.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PaperRadius.action),
                border: Border.all(color: p.rule, width: 1.2),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  tile ? 'Tile' : 'Row',
                  maxLines: 1,
                  style: PaperType.small.copyWith(
                    color: p.inkSoft,
                    fontWeight: FontWeight.w600,
                    fontVariations: const <FontVariation>[
                      FontVariation('wght', 600),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The grip: three short rules, the mark for *hold here and drag*.
class _Grip extends StatelessWidget {
  const _Grip({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 16,
    height: 12,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        for (int i = 0; i < 3; i++)
          Container(
            height: 1.5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
      ],
    ),
  );
}

/// A section held up while it is dragged: a little larger, on a soft
/// shadow, settling back on the drop. Still under Reduce Motion.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.lift, required this.child});

  final Animation<double> lift;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final Paper p = Paper.of(context);
    final bool still = reduced(context);
    return AnimatedBuilder(
      animation: lift,
      builder: (BuildContext context, Widget? child) {
        final double t = still ? 0 : Curves.easeOut.transform(lift.value);
        return Transform.scale(
          scale: 1 + 0.02 * t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.ground,
              borderRadius: BorderRadius.circular(PaperRadius.fill),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: p.ink.withValues(alpha: 0.10 * t),
                  blurRadius: 18 * t,
                  offset: Offset(0, 6 * t),
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
