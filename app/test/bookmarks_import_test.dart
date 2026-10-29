/// What a bookmark import says (ADR-0127): where the links went, what was
/// already here, what could not be read and what was past the cut - and a
/// file with nothing in it says what to choose instead.
library;

import 'package:constellation/sheets/settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an import says where the links went and what was left', () {
    expect(
      importSaid(<String, dynamic>{
        'format': 'pocket',
        'new': 412,
        'already': 3,
        'unreadable': 2,
        'left': 0,
      }),
      '412 links from Pocket are in To read. 3 already here. 2 rows were not '
      'a link.',
    );
    expect(
      importSaid(<String, dynamic>{'format': 'bookmarks', 'new': 1}),
      '1 link is in To read.',
    );
  });

  test('a second import of the same file says so, with no zero', () {
    final String said = importSaid(<String, dynamic>{
      'format': 'raindrop',
      'new': 0,
      'already': 40,
    });
    expect(said, 'Every link in that file is already here.');
    expect(said.contains('0'), isFalse);
  });

  test('a file with no links says what to choose', () {
    expect(
      importSaid(const <String, dynamic>{'format': 'unknown'}),
      startsWith('No links could be read from that file.'),
    );
  });
}
