/// The new answers the frost build reads from the core (ADR-0159): the
/// week ahead, your things, a skill's journal and the day's arc - read
/// whole, and never thrown off by a field that is missing or the wrong shape.
library;

import 'package:constellation/core/answers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the week ahead is read day by day, strips and lines', () {
    final WeekAhead week = WeekAhead.parse('''
{"said":"A full Monday, then the quiz on Friday.","days":[
 {"weekday":"Mon","date":9,"today":true,"line":"2 classes · study · the gym",
  "due":[],"load":285,"stretches":[{"kind":"class","start":600,"minutes":60}]},
 {"weekday":"Fri","date":13,"today":false,"line":"The quiz due","due":["the quiz"],
  "load":0,"stretches":[]}]}
''');
    expect(week.said, 'A full Monday, then the quiz on Friday.');
    expect(week.days, hasLength(2));
    expect(week.days.first.today, isTrue);
    expect(week.days.first.stretches.single.start, 600);
    expect(week.days.last.due, <String>['the quiz']);
  });

  test('your things are counted, found and listed', () {
    final ThingsView things = ThingsView.parse('''
{"notes":48,"pictures":23,"links":61,"documents":7,"new":2,
 "found":[{"title":"Hostel fee","said":"15 Nov","from":"From a PDF: Fee notice",
  "start_ms":1794700800000,"note":null,"capture":"cap-1"}],
 "recent":[{"title":"Fee notice","kind":"PDF","at_ms":1794400000000,"note":null,
  "capture":"cap-1"}]}
''');
    expect(things.notes, 48);
    expect(things.fresh, 2);
    expect(things.found.single.from, 'From a PDF: Fee notice');
    expect(things.recent.single.kind, 'PDF');
  });

  test('a wrong shape reads as nothing rather than throwing', () {
    final WeekAhead week = WeekAhead.parse('{"said":"x","days":"no"}');
    expect(week.days, isEmpty);
    final ThingsView things = ThingsView.parse('{"found":{},"recent":3}');
    expect(things.found, isEmpty);
    expect(things.recent, isEmpty);
  });

  test("the day carries the reader's waking and bed for its arc", () {
    final DayView day = DayView.parse(
      '{"said":null,"quiet":false,"minutes":0,"blocks":[],"nudges":[],'
      '"wake":420,"bed":1410}',
    );
    expect(day.wake, 420);
    expect(day.bed, 1410);
    expect(DayView.parse('{}').wake, 7 * 60, reason: 'an older core');
  });

  test("a skill's sessions are its journal, lessons included", () {
    final PracticeView practice = PracticeView.parse('''
{"skills":[{"skill":"g","name":"Guitar","minutes":70,"target_hours":10000,
 "level":"Beginner","heat":"warm","week_minutes":70,"week_days":1,
 "per_week":4,"session_minutes":45,"achievements":[],"calendar":[],
 "journal":[{"at_ms":1794400000000,"minutes":70,"focus":"barre chords",
  "next":"F major","lesson":"cap-9","lesson_title":"F chord, slowly"}]}],
 "first_day":0,"calendar":[],"week_minutes":70}
''');
    final JournalEntry entry = practice.skills.single.journal.single;
    expect(entry.focus, 'barre chords');
    expect(entry.lessonTitle, 'F chord, slowly');
  });
}
