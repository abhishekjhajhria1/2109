/// What the reader copied somewhere else, offered rather than taken (ADR-0080).
///
/// ## The offer is the whole feature
///
/// Nothing about this text has been written anywhere when this sheet opens. It
/// was read from the clipboard a moment ago, held in memory, and handed here.
/// If the reader closes this sheet it is dropped and **no trace of it exists
/// anywhere** — no op, no file, not even a note that it was offered.
///
/// That is what keeps this compatible with rule 4 of `AGENTS.md`: the explicit
/// user action is the tap on *Keep it*, and everything before that tap is an
/// offer, which is the same thing the companion has always been allowed to
/// make. See ADR-0080 section 1.
///
/// ## Why it is shown at all rather than saved quietly
///
/// A clipboard holds passwords, addresses and half-finished messages far more
/// often than it holds something worth studying. An app that swept it into a
/// permanent, exported, synced log would be doing the single most invasive
/// thing in this product, and it would be doing it silently. So the reader sees
/// exactly what would be kept, in full, before anything happens.
///
/// ## Replies, for a message shared in (ADR-0157)
///
/// A message shared from WhatsApp or Gmail is usually something to answer,
/// not to keep. So above *Keep it* the core offers two or three replies that
/// fit it - *Tomorrow at 4 works for me.* - and a tap copies one and opens
/// the share sheet to send it back where it came from. A message that asks
/// for something also offers *Add to To do*, and one that asks to meet at
/// a time *Add to calendar*. Saekhi sends nothing itself; the message is
/// read to offer these and kept only on *Keep it*.
///
/// ## Why it becomes a note and not a capture
///
/// A capture is something to read later and is sorted by what it is about; a
/// paste is text the reader already has, already chose, and will want to find
/// by its words. A note is the shape that fits, and it opens straight away so
/// the thing can be titled while the reason for keeping it is still in mind.
library;

import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, TextCapitalization;
import 'package:flutter/widgets.dart';

import '../core/answers.dart';
import '../core/brain.dart';
import '../core/calendar.dart';
import '../core/view.dart';
import '../core/when.dart';
import '../design/feel.dart';
import '../design/instrument.dart';
import '../design/kit.dart';
import '../design/skin.dart';
import '../design/tokens.dart';
import '../design/type.dart';
import '../shell/sheet.dart';
import '../shell/shell.dart';
import 'life.dart' show Act;
import 'note.dart';

/// Offers what was on the clipboard, or words shared from another app
/// ([heading] then says so).
void showCaught(
  BuildContext context,
  String text, {
  String heading = 'Keep what you copied?',
  bool shared = false,
}) {
  showSheet(
    context,
    (BuildContext _) =>
        CaughtSheet(text: text, heading: heading, shared: shared),
  );
}

/// The offer.
class CaughtSheet extends StatelessWidget {
  const CaughtSheet({
    super.key,
    required this.text,
    this.heading = 'Keep what you copied?',
    this.shared = false,
    this.replies,
  });

  /// Whether it was shared in rather than copied: only then does it offer
  /// replies (ADR-0157). What sits on a clipboard is not a message to answer.
  final bool shared;

  /// The replies, when a test hands them in; the core's otherwise.
  final ReplyChoices? replies;

  /// The question at the top: the clipboard's, or a share's (ADR-0102).
  final String heading;

  /// The copied text, exactly as the phone handed it over. **Never trimmed,
  /// cleaned or reformatted here** — what is kept has to be what was shown,
  /// and a surface quietly improving somebody's text is a surface they cannot
  /// predict.
  final String text;

  /// How much of it the preview shows before it is cut.
  ///
  /// Generous rather than tidy: the question this sheet asks is *is this worth
  /// keeping*, and a two-line preview of a long paste is not enough to answer
  /// it. Long enough to recognise, short enough that the two rows underneath
  /// are still on screen without scrolling on a small phone.
  static const int _preview = 600;

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final bool cut = text.length > _preview;
    final String shown = cut ? '${text.substring(0, _preview)}…' : text;
    final ReplyChoices? replies = shared
        ? this.replies ??
              CoreHost.maybeActOn(context)?.query<ReplyChoices?>(
                (Brain brain) =>
                    ReplyChoices.parse(brain.replies(text, DateTime.now())),
              )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Heading(heading),
        Text(
          shown,
          style: Typo.body.copyWith(color: p.ink),
          // A cap on the tall case as well as the long one: a paste of six
          // hundred characters with no spaces in it is still one paragraph,
          // and a sheet taller than the phone has no rows on it.
          maxLines: 12,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 10),
        Text(
          _size(text, cut: cut),
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        if (replies != null) _Replies(replies: replies),
        const SizedBox(height: 18),
        Ledger(
          children: <Widget>[
            AppRow(
              flat: true,
              chevron: false,
              title: 'Keep it',
              subtitle: 'Becomes a note you can title and search',
              onTap: () => _keep(context),
            ),
            AppRow(
              flat: true,
              chevron: false,
              title: 'Not this one',
              // Says what happens to it, because the thing people want to know
              // about a feature that reads their clipboard is what it does
              // with the times they say no.
              subtitle: 'Forgotten. Nothing is written down',
              onTap: () => ShellScope.of(context).dismissTop(),
            ),
          ],
        ),
      ],
    );
  }

  /// The one fact worth stating: how much there is.
  ///
  /// Counted in words rather than characters, because words is the unit a
  /// person estimates reading time in and characters is the unit a computer
  /// finds convenient.
  String _size(String text, {required bool cut}) {
    final int words = text
        .split(RegExp(r'\s+'))
        .where((String w) => w.isNotEmpty)
        .length;
    final String counted = words == 1 ? '1 word' : '$words words';
    return cut ? '$counted · shown in part' : counted;
  }

  /// Makes the note, fills it, and opens it.
  ///
  /// **Two ops and then a save**, which is the same path *Write something*
  /// takes — a note exists before it is named, and the text goes in through
  /// `saveNote` so the core runs the same markdown parse and the same block
  /// reconciliation as every other note. Nothing here decides what a block is.
  void _keep(BuildContext context) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;

    String? made;
    host.act((Brain brain) {
      final DateTime now = DateTime.now();
      final String note = brain.createNote(now);
      brain.saveNote(noteId: note, text: text, at: now);
      made = note;
    });

    final ShellScope shell = ShellScope.of(context);
    // Replaced rather than stacked: closing the note should put the reader back
    // where they were, not looking at the offer they already answered.
    shell.dismissTop();

    final String? id = made;
    if (id != null) showNote(context, id);
  }
}

/// The replies to a message shared in, and what else it offers: a line for
/// the list, an event for the calendar (ADR-0157).
class _Replies extends StatefulWidget {
  const _Replies({required this.replies});

  final ReplyChoices replies;

  @override
  State<_Replies> createState() => _RepliesState();
}

/// *Reply later* (ADR-0194): a shared message does not say who sent it, so
/// the name is typed once. Nothing is kept until *Remind me*, and then only
/// the name - never the message.
class _RepliesState extends State<_Replies> {
  final TextEditingController _who = TextEditingController();
  bool _asking = false;

  /// What the core said when it would not keep the name, or null.
  String? _refused;

  ReplyChoices get replies => widget.replies;

  @override
  void dispose() {
    _who.dispose();
    super.dispose();
  }

  void _remind(BuildContext context) {
    final String person = _who.text.trim();
    if (person.isEmpty) return;
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    String? made;
    try {
      host.act(
        (Brain brain) => made = brain.setTask(
          reply: TaskReply(person: person, via: 'shared'),
          at: DateTime.now(),
        ),
      );
    } on BrainError catch (refused) {
      Feel.refused();
      // Kept nowhere, so say why: a name pasted past the core's length
      // would otherwise do nothing at all.
      setState(() => _refused = refused.message);
      return;
    }
    final String? id = made;
    if (id == null) return;
    Feel.done();
    final ShellScope? shell = ShellScope.maybeOf(context);
    shell?.dismissTop();
    shell?.say?.call(
      'On Today, to get back to',
      action: 'Undo',
      onAction: () =>
          host.act((Brain brain) => brain.dropTask(id, DateTime.now())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Palette p = Skin.of(context);
    final String? task = replies.task;
    final DateTime? starts = replies.starts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 22),
        const Heading('Reply'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final String choice in replies.choices)
              Act(label: choice, onTap: () => _reply(context, choice)),
            if (!_asking)
              Act(
                label: 'Reply later',
                soft: true,
                onTap: () => setState(() => _asking = true),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Copied, then you pick where it goes. Saekhi sends nothing itself.',
          style: Typo.caption.copyWith(color: p.inkFaint),
        ),
        if (_asking) ...<Widget>[
          const SizedBox(height: 18),
          Writing(
            controller: _who,
            hint: "Who's it from?",
            capitalization: TextCapitalization.words,
            autofocus: true,
            onSubmitted: (_) => _remind(context),
          ),
          if (_refused case final String refused) ...<Widget>[
            const SizedBox(height: 8),
            Text(refused, style: Typo.sub.copyWith(color: p.ink)),
          ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Act(
                label: 'Remind me',
                main: true,
                onTap: () => _remind(context),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            "A shared message doesn't say who sent it. Nothing is kept "
            'unless you tap Remind me.',
            style: Typo.caption.copyWith(color: p.inkFaint),
          ),
        ],
        if ((replies.toDo && task != null) ||
            (starts != null && canAddToCalendar)) ...<Widget>[
          const SizedBox(height: 18),
          Ledger(
            children: <Widget>[
              if (replies.toDo && task != null)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'Add to To do',
                  subtitle: replies.due == null
                      ? task
                      : '$task · by ${dayNamed(replies.due!, DateTime.now())}',
                  onTap: () => _list(context, task),
                ),
              if (starts != null && canAddToCalendar)
                AppRow(
                  flat: true,
                  chevron: false,
                  title: 'Add to calendar',
                  subtitle: daySaid(starts, DateTime.now()),
                  onTap: () async {
                    final bool ok = await addEvent(_title(), starts, 60);
                    if (!ok && context.mounted) {
                      ShellScope.maybeOf(
                        context,
                      )?.say?.call('No calendar app took it.');
                    }
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// A meeting's event is called what the reply agrees to.
  String _title() => 'Meeting';

  Future<void> _reply(BuildContext context, String choice) async {
    await Clipboard.setData(ClipboardData(text: choice));
    Feel.done();
    final bool sent = await shareText(choice);
    if (!sent && context.mounted) {
      ShellScope.maybeOf(context)?.say?.call('Copied.');
    }
  }

  void _list(BuildContext context, String task) {
    final CoreHostState? host = CoreHost.maybeActOn(context);
    if (host == null) return;
    String? made;
    host.act(
      (Brain brain) => made = brain.setTask(
        title: task,
        due: replies.due,
        at: DateTime.now(),
      ),
    );
    final String? id = made;
    if (id == null) return;
    Feel.done();
    ShellScope.maybeOf(context)?.say?.call(
      'Added to To do',
      action: 'Undo',
      onAction: () =>
          host.act((Brain brain) => brain.dropTask(id, DateTime.now())),
    );
  }
}
