import 'package:constellation/core/read_once.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an answer that came back the same is not read again', () {
    final ReadOnce once = ReadOnce();
    int reads = 0;
    List<int> parse(String json) {
      reads += 1;
      return <int>[json.length];
    }

    final List<int> first = once.read('notes', '[1,2,3]', parse);
    // A fresh string with the same words, as the core hands back each time.
    final String again = <String>['[1,2', ',3]'].join();
    final List<int> second = once.read('notes', again, parse);

    expect(reads, 1);
    expect(identical(first, second), isTrue);
    expect(once.reused, 1);
    expect(once.parsed, 1);
  });

  test('an answer that changed is read afresh', () {
    final ReadOnce once = ReadOnce();
    final String a = once.read('today', '{"n":1}', (String j) => j);
    final String b = once.read('today', '{"n":2}', (String j) => j);
    expect(a, '{"n":1}');
    expect(b, '{"n":2}');
    // And going back is a change too: only the last text is held.
    expect(once.read('today', '{"n":1}', (String j) => j), '{"n":1}');
    expect(once.parsed, 3);
    expect(once.reused, 0);
  });

  test('two calls with the same words are kept apart', () {
    final ReadOnce once = ReadOnce();
    final Object notes = once.read('notes', '[]', (String j) => Object());
    final Object tasks = once.read('tasks', '[]', (String j) => Object());
    expect(identical(notes, tasks), isFalse);
  });

  test('an answer that reads as nothing is held as nothing', () {
    final ReadOnce once = ReadOnce();
    int reads = 0;
    String? parse(String json) {
      reads += 1;
      return null;
    }

    expect(once.read<String?>('outlook', 'null', parse), isNull);
    expect(once.read<String?>('outlook', 'null', parse), isNull);
    expect(reads, 1);
  });
}
