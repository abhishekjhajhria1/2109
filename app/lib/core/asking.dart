/// What the reader typed into Ask, and what the core said to it (ADR-0157,
/// ADR-0163, ADR-0165, ADR-0183; moved here from `screens/chat.dart` by
/// ADR-0191 so the + Ask sheet and the old Ask screen ask the core one way).
///
/// The order is the old screen's, word for word: **a rule first**, then **a
/// job**, then **something said to be done**, then **a question about the
/// day**, and only then a reminder, an answer from what was kept, a search
/// and the concepts named. Each step is the core's; this file decides
/// nothing but the order, which is itself the decision of those ADRs.
///
/// [readingOf] is the + Ask sheet's reading as the reader types: the steps
/// that cost nothing - a rule, a deed, a question about the day, a reminder
/// - and never a job, a search or the phone's model, which wait for Go.
/// Nothing here writes: an offer is written only on its tap.
library;

import 'package:flutter/widgets.dart';

import 'answers.dart';
import 'brain.dart';
import 'view.dart';

/// What the core said to one thing the reader typed, read once when it was
/// sent: an answer is about the moment it was asked.
class Exchange {
  const Exchange({
    required this.said,
    required this.at,
    this.intention,
    this.asked = Asked.none,
    this.found = Found.none,
    this.concepts = const <Touched>[],
    this.job,
    this.told,
    this.deed,
    this.readAs,
    this.reading = false,
  });

  /// The same exchange, with what the phone's own model understood
  /// (ADR-0180) in place of what the rules found nothing for.
  Exchange understood(Understood? by) => Exchange(
    said: said,
    at: at,
    intention: by?.intention ?? intention,
    asked: by == null ? asked : Asked.none,
    found: by == null ? found : Found.none,
    concepts: concepts,
    job: job,
    told: by?.told ?? told,
    deed: by?.deed ?? deed,
    readAs: by?.readAs,
  );

  /// What the reader typed.
  final String said;

  /// When they sent it, so *at 6* means the six after this.
  final DateTime at;

  /// Something to put on the list, as the core read it, or null.
  final IntentionRead? intention;

  /// The answer from what was kept, when the core read a question.
  final Asked asked;

  /// What a search of the reader's own words found.
  final Found found;

  /// Concepts the words named.
  final List<Touched> concepts;

  /// A job the words gave, done as far as the phone can (ADR-0157), or null.
  final Job? job;

  /// An answer about the reader's own day (ADR-0163), or null.
  final Told? told;

  /// Something said to be done to the day, offered for a tap (ADR-0165).
  final Deed? deed;

  /// What the phone's own model read the words as (ADR-0180), when the
  /// answer above came from its reading: *done with chem lab*.
  final String? readAs;

  /// Whether the phone's own model is reading the words now.
  final bool reading;

  /// Whether the rules found something to do or answer - the cases the
  /// phone's model is never asked about.
  bool get acted =>
      job != null || told != null || deed != null || intention != null;

  /// Whether the core had anything at all to say.
  bool get answered =>
      job != null ||
      told != null ||
      deed != null ||
      intention != null ||
      asked.asking ||
      found.hits.isNotEmpty ||
      concepts.isNotEmpty;
}

/// The core's answers to [said], or what a test hands in.
typedef Answerer = Exchange Function(String said, DateTime at);

/// The whole cascade, against the core [context] can reach.
Exchange answerSaid(BuildContext context, String said, DateTime at) {
  final CoreHostState? host = CoreHost.maybeActOn(context);
  final Brain? brain = host?.brain;
  if (host == null || brain == null) return Exchange(said: said, at: at);
  // **A rule first** (ADR-0183): "never study after 11", "keep Sundays
  // free". The reader is saying how every day should go, which no other
  // reading would take; offered, and kept only on the tap.
  final Deed? rule = host.rule(said);
  if (rule != null) return Exchange(said: said, at: at, deed: rule);
  // **Then a job** (ADR-0157): words that ask for something to be done -
  // written, scheduled, planned - are that, not a line for the list.
  final Job? job = host.job(said);
  if (job != null) return Exchange(said: said, at: at, job: job);
  // **Then focus time** (plan 2026-12-08-goldmine step 2): "focus on the
  // deck for 2 hours" is offered as the deck held in the longest free
  // stretch of today's work hours. Offered, not written.
  final Deed? focus = host.focus(said);
  if (focus != null) return Exchange(said: said, at: at, deed: focus);
  // **Then something said to be done** (ADR-0165): "gym done", "I
  // attended Physics". Before the day's questions, because "I attended
  // Physics class" names a class and asks nothing. Offered, not written.
  final Deed? deed = host.deed(said);
  if (deed != null) return Exchange(said: said, at: at, deed: deed);
  // **Then the day itself** (ADR-0163): "what's next?", "am I free at
  // 5?" are answered from the plan, not looked for in what was kept.
  final Told? told = host.about(said);
  if (told != null) return Exchange(said: said, at: at, told: told);
  final Asked asked = Asked.parse(brain.ask(said, at));
  final IntentionRead? read = IntentionRead.parse(
    brain.intentionRead(said, now: at),
  );
  return Exchange(
    said: said,
    at: at,
    // **Offered when the words asked for it** - *remind me*, *remember
    // to* - or say when and are not a question, as the core reads them.
    // "What is due today?" is timed, and it is a question, not a task
    // called "what is due".
    intention: read != null && read.offered ? read : null,
    asked: asked,
    found: asked.asking ? Found.none : Found.parse(brain.search(said)),
    concepts: Heard.parse(brain.heard(said, const <String>[])).named,
  );
}

/// What the words would do, read while they are typed (ADR-0191): a title,
/// a line under it, and - when it changes the day - the one button that
/// does it. Every word of it is the core's.
class Reading {
  const Reading({
    required this.title,
    this.line,
    this.go,
    this.deed,
    this.intention,
    this.words,
  });

  /// What it is: the core's question for a deed, its answer for the day,
  /// the task's title for a reminder.
  final String title;

  /// Under the title: when a reminder is, the first line of an answer.
  final String? line;

  /// The ink button's words, or null for an answer, which changes nothing.
  final String? go;

  /// The offer the button writes, for a rule or a deed.
  final Deed? deed;

  /// The reminder the button adds, for one.
  final IntentionRead? intention;

  /// The words this was read from: what the button keeps, even when the
  /// field has moved on since and its new reading has not come yet.
  final String? words;

  /// Whether tapping it changes anything - what decides between *Nothing
  /// changes until you tap* and *Answered on this phone*.
  bool get changes => go != null;
}

/// The cheap readings, in the cascade's order, with a job, a search, what
/// was kept and the phone's model left for Go. Null when none of them reads
/// anything: the sheet stays as it was.
Reading? readingOf(BuildContext context, String said, DateTime at) {
  final String words = said.trim();
  if (words.isEmpty) return null;
  final CoreHostState? host = CoreHost.maybeActOn(context);
  final Brain? brain = host?.brain;
  if (host == null || brain == null) return null;
  final Deed? rule = host.rule(words);
  if (rule != null) return Reading(title: rule.said, go: rule.go, deed: rule);
  // A job reads as nothing here, not as the reminder it might also parse
  // as: Go shows what it is.
  if (host.job(words) != null) return null;
  final Deed? focus = host.focus(words);
  if (focus != null) {
    return Reading(title: focus.said, go: focus.go, deed: focus);
  }
  final Deed? deed = host.deed(words);
  if (deed != null) return Reading(title: deed.said, go: deed.go, deed: deed);
  final Told? told = host.about(words);
  if (told != null) {
    return Reading(
      title: told.said,
      line: told.lines.isEmpty ? null : told.lines.first,
    );
  }
  final IntentionRead? read = IntentionRead.parse(
    brain.intentionRead(words, now: at),
  );
  // A reminder only when the core offers one - the words asked for it, or
  // said when and asked nothing - the same test Go makes, so the reading
  // never offers a task Go would not.
  if (read == null || !read.offered) return null;
  return Reading(
    title: read.title,
    line: read.when,
    go: read.go,
    intention: read,
    words: words,
  );
}
