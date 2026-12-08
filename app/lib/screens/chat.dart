/// What Ask answers with: the thread of things asked, and the cards that
/// show what the core said - an answer about the day, a change offered, a
/// job done as far as this phone can, a line for To do.
///
/// Ask was a destination from 5 Nov 2026 (ADR-0150); the + Ask sheet
/// (`sheets/plus.dart`, ADR-0191) replaced the screen, and ADR-0197 deleted
/// it. What is left here is what + Ask shows after Go:
///
/// - **Something to do** - *remind me to call Asha at 6* - is read by the
///   core (`intentionRead`, ADR-0116) and offered as a line for To do,
///   written only on *Add* (rule 4: nothing recorded without a tap).
/// - **A question about the day** is answered by the core (ADR-0163), with a
///   link to where it is seen whole (`placeOf`, keyed by the core's place
///   word since ADR-0197).
/// - **A question** is answered from what the reader kept (`ask`, ADR-0129),
///   cited, with *Word this with your AI* when they allowed it (ADR-0143).
/// - **A job** - *email my professor that I'll miss class tomorrow* - is
///   done as far as this phone can do it (ADR-0157), the steps listed after
///   the fact. Nothing leaves the phone from here.
/// - **Words that name a concept** open that concept (ADR-0070, ADR-0147).
/// - **Anything else** is searched in what they wrote and kept; once the
///   reader downloaded the phone's own small model (ADR-0180), it reads a
///   sentence nothing above answered, and *Read as "..."* says so.
///
/// The thread lives while the sheet does, and is written nowhere: what was
/// asked is not a fact about what the reader knows. What *Add* puts in To do
/// is kept, as every task is.
library;

import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/messages.dart';
import '../core/calendar.dart';
import '../core/asking.dart';
import '../core/view.dart';
import '../core/understanding.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/glyph.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/metrics.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/shell.dart';
import '../sheets/concept.dart';
import '../sheets/life.dart' show Act;
import '../sheets/doors.dart';
import '../sheets/tasks.dart' show intentionSaid;
import 'desk.dart' show FoundList, KeptAnswer;

export '../core/asking.dart' show Answerer, Exchange;

/// The thread of things asked and answered, and the taps on its offers -
/// Ask's, and the + Ask sheet's after Go (ADR-0191), so the two ask, add and
/// do one way. Nothing is written but on a tap.
mixin AskingThread<T extends StatefulWidget> on State<T> {
  /// Everything asked here, oldest first. Lives as long as the screen or
  /// the sheet does, and is written nowhere.
  final List<Exchange> thread = <Exchange>[];

  /// Which exchanges' lines are on the list now, by position in [thread].
  final Set<int> added = <int>{};

  /// Which exchanges' offered changes were made (ADR-0165), by position.
  final Set<int> did = <int>{};

  /// The core's answers by default; a test gives literal ones.
  Answerer? get givenAnswer => null;

  /// Puts a line on the list and answers the task's id; the core by default.
  String? Function(String said, DateTime at)? get givenAdd => null;

  /// Makes an offered change; the core by default.
  void Function(Deed deed)? get givenDeed => null;

  /// The phone's own model and the core's answer to its reading (ADR-0180);
  /// both by default, when the model is on the phone.
  Future<Understood?> Function(String said)? get givenUnderstand => null;

  /// Asks [said] and puts the answer at the end of [thread]. False when
  /// there was nothing to ask.
  bool ask(String said) {
    if (said.isEmpty) return false;
    final DateTime at = DateTime.now();
    final Answerer? given = givenAnswer;
    final Exchange answered = given != null
        ? given(said, at)
        : answerSaid(context, said, at);
    final bool asking =
        !answered.acted &&
        (givenUnderstand != null || (_model?.ready ?? false));
    setState(() {
      thread.add(
        asking
            ? Exchange(
                said: answered.said,
                at: answered.at,
                asked: answered.asked,
                found: answered.found,
                concepts: answered.concepts,
                reading: true,
              )
            : answered,
      );
    });
    if (asking) unawaited(_understand(thread.length - 1, answered));
    return true;
  }

  /// The phone's own model, when this runs under the core.
  Understanding? get _model => CoreHost.maybeActOn(context)?.understanding;

  /// Asks the phone's own model about words the rules found nothing in
  /// (ADR-0180), and puts the core's answer to its reading in place. The
  /// model only names; the core finds, words and builds - and nothing is
  /// written until the reader taps. No reading, or one that names nothing
  /// the log holds, leaves the rules' answer as it was.
  Future<void> _understand(int index, Exchange answered) async {
    final Future<Understood?> Function(String)? given = givenUnderstand;
    final Understood? by = given != null
        ? await given(answered.said)
        : await _byModel(answered.said);
    if (!mounted || index >= thread.length) return;
    setState(() => thread[index] = answered.understood(by));
  }

  /// The phone's model reads [said] under the core's prompt, and the core
  /// answers what it wrote.
  Future<Understood?> _byModel(String said) async {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final String? prompt = host?.understoodPrompt(said);
    if (host == null || prompt == null) return null;
    final String? written = await host.understanding.read(prompt);
    if (!mounted || written == null) return null;
    return CoreHost.maybeActOn(context)?.understood(said, written);
  }

  /// The tap on an offered change (ADR-0165): the op is written now, and
  /// only now.
  void doAt(int index) {
    final Deed? deed = thread[index].deed;
    if (deed == null || did.contains(index)) return;
    if (!writeDeed(deed)) return;
    setState(() => did.add(index));
  }

  /// Appends [deed]'s op - the one way an offer is written. False if it was
  /// not.
  bool writeDeed(Deed deed) {
    final void Function(Deed)? given = givenDeed;
    if (given != null) {
      given(deed);
    } else {
      final CoreHostState? host = CoreHost.maybeActOn(context);
      if (host == null) return false;
      try {
        host.act((Brain brain) => brain.append(deed.op));
      } on BrainError {
        Feel.refused();
        return false;
      }
    }
    Feel.done();
    return true;
  }

  void addAt(int index) {
    final String? task = addSaid(thread[index].said);
    if (task == null) return;
    setState(() => added.add(index));
    sayingAdded(
      task,
      undone: () {
        if (mounted) setState(() => added.remove(index));
      },
    )();
  }

  /// Puts what was said on the list, as the core reads it - the one way a
  /// line is added from Ask. Answers the task's id, or null.
  String? addSaid(String said) {
    final DateTime now = DateTime.now();
    String? made;
    final String? Function(String, DateTime)? given = givenAdd;
    if (given != null) {
      made = given(said, now);
    } else {
      final CoreHostState? host = CoreHost.maybeActOn(context);
      if (host == null) return null;
      try {
        host.act((Brain brain) => made = brain.addIntention(said, now));
      } on BrainError {
        Feel.refused();
        return null;
      }
    }
    if (made != null) Feel.done();
    return made;
  }

  /// *Added to To do*, with Undo that drops the task again - the shell and
  /// the core found now, said when the returned function runs, which may be
  /// after a sheet holding this has closed.
  VoidCallback sayingAdded(String task, {VoidCallback? undone}) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    final ShellScope? shell = ShellScope.maybeOf(context);
    return () => shell?.say?.call(
      'Added to To do',
      action: host == null ? null : 'Undo',
      onAction: host == null
          ? null
          : () {
              host.act((Brain b) => b.dropTask(task, DateTime.now()));
              undone?.call();
            },
    );
  }
}

/// The place an answer about the day points at (ADR-0163): the words for
/// its link and what it opens, from the core's place word (`placeFor`,
/// ADR-0197). Null where there are no doors (a test) or the core named
/// none. The + Ask sheet (ADR-0191) links an answer this way.
(String, void Function(BuildContext))? placeOf(Told? told, RootDoors? doors) =>
    told == null || doors == null ? null : placeFor(told.door, doors);

/// One thing asked, and everything the core said to it. Public since
/// ADR-0191: the + Ask sheet's thread after Go shows the same card, in the
/// old look until R3 redraws it.
class SaidCard extends StatelessWidget {
  const SaidCard({
    super.key,
    required this.exchange,
    required this.added,
    required this.onAdd,
    this.place,
    this.onPlace,
    this.did = false,
    this.onDo,
  });

  final Exchange exchange;
  final bool added;
  final VoidCallback onAdd;

  /// Where an answer about the day can be seen whole: the link's words and
  /// what it opens.
  final (String, void Function(BuildContext))? place;

  /// Opens [place] in place of opening it from this card - the + Ask sheet
  /// closes into its key first, then opens it from there.
  final void Function(void Function(BuildContext) open)? onPlace;

  /// Whether the offered change was made, and the tap that makes it.
  final bool did;
  final VoidCallback? onDo;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Exchange e = exchange;
    final IntentionRead? read = e.intention;
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // What the reader said, as they said it: theirs, so in full ink and
          // set apart by a rule rather than a bubble.
          Semantics(
            label: 'You asked: ${e.said}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(color: p.accent, width: M.hair * 3),
                ),
              ),
              child: Text(e.said, style: Typo.body.copyWith(color: p.ink)),
            ),
          ),
          if (e.reading)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                'Reading it another way, on this phone…',
                style: Typo.sub.copyWith(color: p.inkSoft),
              ),
            ),
          if (e.job != null) JobCard(job: e.job!, at: e.at),
          if (e.deed != null) DeedOffer(deed: e.deed!, did: did, onDo: onDo),
          if (e.told != null)
            ToldAnswer(
              told: e.told!,
              link: place?.$1,
              onOpen: place == null
                  ? null
                  : () => onPlace != null
                        ? onPlace!(place!.$2)
                        : place!.$2(context),
            ),
          if (read != null) ...<Widget>[
            const SizedBox(height: 18),
            const Heading('For To do'),
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: read.title,
                  subtitle: added
                      ? 'In To do'
                      : read.timed
                      ? intentionSaid(read, e.at)
                      : 'No time said',
                  trailing: added ? null : _AddButton(onTap: onAdd),
                ),
              ],
            ),
          ],
          if (e.asked.asking)
            KeptAnswer(asked: e.asked, question: e.said)
          else if (e.found.hits.isNotEmpty)
            FoundList(found: e.found),
          if (e.concepts.isNotEmpty) ...<Widget>[
            const SizedBox(height: 22),
            const Heading('In your roadmaps'),
            Ledger(
              children: <Widget>[
                for (final Touched c in e.concepts)
                  AppRow(
                    flat: true,
                    title: c.title,
                    subtitle: 'Open it, or have it explained another way',
                    onTap: () => showConcept(context, c.concept),
                  ),
              ],
            ),
          ],
          // Whose reading this was, said plainly (ADR-0180): the model only
          // read the words; every word above is the core's.
          if (e.readAs != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Read as \u201c${e.readAs}\u201d by the model on this phone.',
                style: Typo.sub.copyWith(color: p.inkSoft),
              ),
            ),
          if (!e.answered && !e.reading) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              'Nothing on this phone answers that yet. Ask about your day, '
              'To do, something you kept, or a topic in your roadmaps.',
              style: Typo.body.copyWith(color: p.inkSoft),
            ),
            const _ModelOffer(),
          ],
        ],
      ),
    );
  }
}

/// Ask's one offer of the phone's own model (ADR-0180), under words nothing
/// answered: what it would do, how big it is, and *Not now*, which is
/// final here - Settings still has it. Absent when this build names no model,
/// when it is already here or on its way, and once declined.
class _ModelOffer extends StatelessWidget {
  const _ModelOffer();

  @override
  Widget build(BuildContext context) {
    final Understanding? model = CoreHost.maybeActOn(context)?.understanding;
    if (model == null || !model.offered) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: model,
      builder: (BuildContext context, _) {
        final Palette p = Skin.of(context);
        if (model.declined || model.state == ModelState.ready) {
          return const SizedBox.shrink();
        }
        if (model.state != ModelState.none &&
            model.state != ModelState.failed) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(model.line, style: Typo.sub.copyWith(color: p.inkSoft)),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Saekhi can learn to understand sentences said many more '
                'ways, in English and Hinglish, with a small model kept on '
                'this phone. About $modelMegabytes MB, on Wi-Fi only.',
                style: Typo.body.copyWith(color: p.inkSoft),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Act(label: 'Download', soft: true, onTap: model.fetch),
                  const SizedBox(width: 10),
                  Act(label: 'Not now', onTap: model.decline),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A change the reader said, offered for one tap (ADR-0165): the core's
/// question, and one button that makes it so. Once made, the button is gone
/// and the core's own words say it is done.
class DeedOffer extends StatelessWidget {
  const DeedOffer({super.key, required this.deed, this.did = false, this.onDo});

  final Deed deed;
  final bool did;
  final VoidCallback? onDo;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              did ? deed.done : deed.said,
              style: Typo.title(context).copyWith(color: p.ink),
            ),
          ),
          if (!did) ...<Widget>[
            const SizedBox(height: 12),
            Act(label: deed.go, main: true, onTap: onDo ?? () {}),
            const SizedBox(height: 6),
            Text(
              'Nothing changes until you tap.',
              style: Typo.sub.copyWith(color: p.inkSoft),
            ),
          ],
        ],
      ),
    );
  }
}

/// An answer about the reader's own day (ADR-0163): the core's sentence, a
/// few lines under it, and a way to the place that shows the whole of it.
/// Every word but the link's is the core's.
class ToldAnswer extends StatelessWidget {
  const ToldAnswer({super.key, required this.told, this.link, this.onOpen});

  final Told told;

  /// The link's words, with [onOpen], when there is a place to open.
  final String? link;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? words = link;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            liveRegion: true,
            child: Text(
              told.said,
              style: Typo.title(context).copyWith(color: p.ink),
            ),
          ),
          if (told.lines.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Ledger(
              children: <Widget>[
                for (final String line in told.lines)
                  AppRow(flat: true, title: line),
              ],
            ),
          ],
          if (words != null && onOpen != null)
            Ledger(
              children: <Widget>[
                AppRow(flat: true, title: words, onTap: onOpen),
              ],
            ),
        ],
      ),
    );
  }
}

/// A job, done as far as this phone can do it (ADR-0157): what came of it
/// - the draft, the event, the plan - with the one button that hands it on,
/// and under it the steps it took, after the fact. Public for the tests.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job, required this.at});

  final Job job;

  /// When it was asked, so *tomorrow* is said from then.
  final DateTime at;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final Job j = job;
    final DateTime? starts = j.starts;
    final String heading = switch (j.kind) {
      'draft' => j.channel == 'email' ? 'Your email' : 'Your message',
      'event' => 'Your event',
      'alarm' => 'Your alarm',
      'timer' => 'Your timer',
      'directions' => 'Directions',
      'call' => 'A call',
      _ => 'Your plan',
    };
    // The phone's own things (ADR-0186): one row saying what will be set.
    final ({String title, String? sub})? thing = switch (j.kind) {
      'alarm' when j.hour != null && j.minute != null => (
        title: _clock(j.hour!, j.minute!),
        sub: (j.label ?? '').isEmpty ? null : j.label,
      ),
      'timer' when j.seconds != null => (
        title: _length(j.seconds!),
        sub: (j.label ?? '').isEmpty ? null : j.label,
      ),
      'directions' when j.place != null => (title: j.place!, sub: null),
      'call' when j.who != null => (
        title: _callee(context, j)?.name ?? j.who!,
        sub:
            _dialled(context, j) ??
            'Say the number, or pick ${j.who} under Messages while '
                "you're busy, and Saekhi can call.",
      ),
      _ => null,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Signed by its helper, as an offer on Today is (ADR-0157).
          if (j.helper.isNotEmpty)
            Text(j.helper, style: Typo.instrument.copyWith(color: p.inkFaint)),
          Heading(heading),
          if (j.kind == 'draft')
            // On the sheet's paper, as a draft is in + Ask: the glass went
            // in M5 (ADR-0205).
            DecoratedBox(
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(R.card),
                border: Border.all(color: p.rule),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (j.to != null)
                      Text(
                        'To ${j.to}',
                        style: Typo.sub.copyWith(color: p.inkSoft),
                      ),
                    if (j.subject != null && j.channel == 'email') ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        j.subject!,
                        style: weighted(Typo.row, 600).copyWith(color: p.ink),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      j.body ?? '',
                      style: Typo.body.copyWith(color: p.ink, height: 1.5),
                    ),
                  ],
                ),
              ),
            )
          else if (thing != null)
            Ledger(
              children: <Widget>[
                AppRow(flat: true, title: thing.title, subtitle: thing.sub),
              ],
            )
          else if (j.kind == 'event' && starts != null)
            Ledger(
              children: <Widget>[
                AppRow(
                  flat: true,
                  title: j.title ?? '',
                  subtitle:
                      '${capitalised(daySaid(starts, at))} · '
                      '${j.minutes ?? 60} min',
                ),
              ],
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            // Sized to their words, side by side until the type is large.
            children: <Widget>[
              for (final Widget hand in _hands(context, j))
                IntrinsicWidth(child: hand),
            ],
          ),
          if (j.steps.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Text(
              'What Saekhi did',
              style: Typo.section.copyWith(color: p.inkSoft),
            ),
            const SizedBox(height: 6),
            for (final String step in j.steps)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Glyph(
                        Glyphs.ticked,
                        size: 14 * drawScale(context),
                        color: p.inkFaint,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        step,
                        style: Typo.sub.copyWith(
                          color: p.inkSoft,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  /// The buttons that hand the job on: to the email app, the share sheet,
  /// the calendar, or back to Today. Each one's failure is said, never
  /// swallowed.
  List<Widget> _hands(BuildContext context, Job j) {
    final ShellScope? shell = ShellScope.maybeOf(context);
    void said(bool ok, String failed) {
      if (!ok) shell?.say?.call(failed);
    }

    switch (j.kind) {
      case 'draft':
        final String words = j.body ?? '';
        return <Widget>[
          if (j.channel == 'email')
            Act(
              label: 'Open in email',
              main: true,
              onTap: () async => said(
                await openDraft(j.subject ?? '', words),
                'No email app took it.',
              ),
            )
          // **To someone on the reader's list, with a number** (ADR-0182):
          // a text Saekhi sends itself when they allowed it as the phone's
          // assistant - a few seconds to undo - else their chat, written.
          else if (_person(context, j) case final Picked person) ...<Widget>[
            if (_texting(context))
              Act(
                label: 'Text ${person.name}',
                main: true,
                onTap: () => _textWithUndo(context, person, words),
              ),
            Act(
              label: 'Open in WhatsApp',
              main: !_texting(context),
              onTap: () async => said(
                await CoreHost.maybeActOn(
                  context,
                )!.openChat(person.number, words),
                'No messaging app took it.',
              ),
            ),
          ] else
            Act(
              label: 'Send',
              main: true,
              onTap: () async =>
                  said(await shareText(words), 'Nothing took it.'),
            ),
          Act(
            label: 'Copy',
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: words));
              Feel.done();
              shell?.say?.call('Copied.');
            },
          ),
        ];
      case 'event':
        final DateTime? starts = j.starts;
        if (starts == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Add to calendar',
            main: true,
            onTap: () async => said(
              await addEvent(j.title ?? '', starts, j.minutes ?? 60),
              'No calendar app took it.',
            ),
          ),
        ];
      case 'alarm':
        final int? hour = j.hour, minute = j.minute;
        if (hour == null || minute == null || !canAddToCalendar) {
          return const <Widget>[];
        }
        return <Widget>[
          Act(
            label: 'Set alarm',
            main: true,
            onTap: () async => said(
              await setAlarm(hour, minute, j.label ?? ''),
              'No clock app took it.',
            ),
          ),
        ];
      case 'timer':
        final int? seconds = j.seconds;
        if (seconds == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Start timer',
            main: true,
            onTap: () async => said(
              await startTimer(seconds, j.label ?? ''),
              'No clock app took it.',
            ),
          ),
        ];
      case 'directions':
        final String? place = j.place;
        if (place == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Open in Maps',
            main: true,
            onTap: () async =>
                said(await openPlace(place), 'No maps app took it.'),
          ),
        ];
      case 'call':
        final String? dial = _dialled(context, j);
        if (dial == null || !canAddToCalendar) return const <Widget>[];
        return <Widget>[
          Act(
            label: 'Call ${_callee(context, j)?.name ?? j.who ?? ''}'.trim(),
            main: true,
            onTap: () async =>
                said(await openDial(dial), 'No phone app took it.'),
          ),
        ];
      default:
        return <Widget>[
          Act(label: 'See Today', main: true, onTap: () => shell?.dismissTop()),
        ];
    }
  }
}

/// The person on the reader's list a message is to, with a number, or null.
/// `06:30`, as the phone's clock shows a time.
String _clock(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// `1 h 30 min`, `25 min`, `90 s`.
String _length(int seconds) {
  final int h = seconds ~/ 3600, m = seconds ~/ 60 % 60, s = seconds % 60;
  return <String>[
    if (h > 0) '$h h',
    if (m > 0) '$m min',
    if (s > 0) '$s s',
  ].join(' ');
}

/// Who a call is for, when they are among the people the reader picked
/// (ADR-0182) and have a number. Nobody else's number is ever looked up.
Picked? _callee(BuildContext context, Job j) {
  final String? who = j.who;
  if (who == null || j.number != null) return null;
  final Picked? person = CoreHost.maybeActOn(context)?.messaging.named(who);
  return person != null && person.number.isNotEmpty ? person : null;
}

/// The digits the dialler gets: the number said, else a picked person's.
String? _dialled(BuildContext context, Job j) {
  final String? raw = j.number ?? _callee(context, j)?.number;
  if (raw == null) return null;
  final String digits = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  return RegExp(r'^\+?[0-9]{6,15}$').hasMatch(digits) ? digits : null;
}

Picked? _person(BuildContext context, Job j) {
  final String? to = j.to;
  if (to == null) return null;
  final Picked? person = CoreHost.maybeActOn(context)?.messaging.named(to);
  return person != null && person.number.isNotEmpty ? person : null;
}

/// Whether a text may go without the messaging app: the reader's
/// `ActingAllowed { send_sms }`, and Saekhi the assistant with the permission.
bool _texting(BuildContext context) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  return (host?.view?.signals['send_sms'] ?? false) &&
      (host?.messaging.smsReady ?? false);
}

/// Sends [words] to [person] by SMS after five seconds, unless the reader
/// taps *Undo* first: a text cannot be taken back once it goes.
void _textWithUndo(BuildContext context, Picked person, String words) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  final ShellScope? shell = ShellScope.maybeOf(context);
  if (host == null) return;
  bool undone = false;
  shell?.say?.call(
    'Texting ${person.name} in 5 seconds',
    action: 'Undo',
    onAction: () => undone = true,
  );
  unawaited(
    Future<void>.delayed(const Duration(seconds: 5), () async {
      if (undone) return;
      final bool sent = await host.messaging.sms(person.number, words);
      shell?.say?.call(
        sent ? 'Sent to ${person.name}' : 'The text did not go.',
      );
      if (sent) Feel.done();
    }),
  );
}

/// `today at 4 pm` as the first words of a line.
String capitalised(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    return Semantics(
      button: true,
      label: 'Add to To do',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: M.touch * drawScale(context),
            minWidth: M.touch,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            'Add',
            style: weighted(Typo.body, 600).copyWith(color: p.accent),
          ),
        ),
      ),
    );
  }
}
