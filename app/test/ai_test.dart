/// The reader's own key, on this side of the boundary (ADR-0070).
///
/// The core is tested where it lives — what is sent, what is accepted, and
/// which addresses a key may cross, all in `wire/tests/your_own_key.rs`. What
/// is only true here is the keyring and the cache: that a key can be put down
/// and picked up, that forgetting a key forgets what it paid for, and that a
/// setup written by one launch is read by the next.
///
/// **No test here opens a socket.** The one method that would is `Assistant`'s
/// `_post`, and it is reached only with a `Brain`, which needs the built core.
library;

import 'dart:convert';
import 'dart:io';

import 'package:constellation/core/ai.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The keyring asks the platform whether it can protect anything. There is no
  // platform here, so the channel throws and the fallback answers — which is
  // the path a desktop takes, and the one worth testing.
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('constellation-ai'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('the providers the core offers are read in its order', () {
    const String offered = '''
[{"id":"gemini","name":"Google Gemini","dialect":"openai",
  "base_url":"https://generativelanguage.googleapis.com/v1beta/openai",
  "model":"gemini-2.5-flash","key_at":"https://aistudio.google.com/apikey",
  "note":"A free key with no card."},
 {"id":"custom","name":"Something else","dialect":"openai","base_url":"",
  "model":"","key_at":"","note":"Any OpenAI-shaped address."}]''';

    final List<AiProvider> providers = AiProvider.parseAll(offered);

    expect(providers.first.id, 'gemini');
    expect(providers.first.keyAt, 'https://aistudio.google.com/apikey');
    expect(
      providers.last.baseUrl,
      isEmpty,
      reason: 'an empty address is a real answer: the reader types one',
    );
  });

  test('a setup carries a provider and a model, and never a key', () {
    const AiSetup setup = AiSetup(
      provider: 'gemini',
      dialect: 'openai',
      baseUrl: 'https://example.test/v1',
      model: 'gemini-2.5-flash',
    );

    final Map<String, dynamic> written = setup.toJson();
    expect(jsonEncode(written).toLowerCase(), isNot(contains('key')));

    final AiSetup? back = AiSetup.read(written);
    expect(back?.provider, 'gemini');
    expect(back?.model, 'gemini-2.5-flash');

    expect(
      jsonDecode(setup.endpoint),
      <String, dynamic>{
        'dialect': 'openai',
        'base_url': 'https://example.test/v1',
        'model': 'gemini-2.5-flash',
      },
      reason: 'exactly the three things the core checks, and nothing else',
    );
  });

  test('nothing set up reads as nothing, rather than as a default', () {
    expect(AiSetup.read(<String, dynamic>{}), isNull);
    expect(AiSetup.read(<String, dynamic>{'provider': ''}), isNull);
  });

  test('an answer is words and what they cost', () {
    final AiAnswer answer = AiAnswer.parse(
      '{"purpose":"summarise","said":"A guide.","tokens_in":9,"tokens_out":2}',
    );
    expect(answer.said, 'A guide.');
    expect(answer.tokensIn, 9);
    expect(answer.tokensOut, 2);
  });

  test('a key is put down, picked up, and let go', () async {
    final Secrets secrets = await Secrets.open(dir);

    expect(
      secrets.encrypted,
      isFalse,
      reason:
          'there is no keystore here, and it says so rather than implying one',
    );
    expect(await secrets.get('provider-key'), isNull);

    await secrets.put('provider-key', 'sk-test-abc');
    expect(await secrets.get('provider-key'), 'sk-test-abc');

    await secrets.forget('provider-key');
    expect(await secrets.get('provider-key'), isNull);
  });

  test('what was set up survives the next launch', () async {
    final Assistant first = await Assistant.open(dir);
    expect(first.setup, isNull);
    expect(await first.ready, isFalse);

    await first.use(
      const AiSetup(
        provider: 'gemini',
        dialect: 'openai',
        baseUrl: 'https://example.test/v1',
        model: 'gemini-2.5-flash',
      ),
      'sk-test-abc',
    );

    final Assistant next = await Assistant.open(dir);
    expect(next.setup?.provider, 'gemini');
    expect(await next.ready, isTrue);
  });

  test('the key is never written where the log is', () async {
    final Assistant assistant = await Assistant.open(dir);
    await assistant.use(
      const AiSetup(
        provider: 'gemini',
        dialect: 'openai',
        baseUrl: 'https://example.test/v1',
        model: 'gemini-2.5-flash',
      ),
      'sk-test-abc',
    );

    final File settings = File('${dir.path}${Platform.pathSeparator}ai.json');
    expect(settings.existsSync(), isTrue);
    expect(
      settings.readAsStringSync(),
      isNot(contains('sk-test-abc')),
      reason: 'the choice and the secret are different files, on purpose',
    );
  });

  test('forgetting a key forgets what it paid for', () async {
    final Assistant assistant = await Assistant.open(dir);
    await assistant.use(
      const AiSetup(
        provider: 'gemini',
        dialect: 'openai',
        baseUrl: 'https://example.test/v1',
        model: 'gemini-2.5-flash',
      ),
      'sk-test-abc',
    );

    // Stand in for an answer already paid for, written the way `_remember`
    // writes one, so this test does not need a provider to have answered.
    final File cache = File(
      '${dir.path}${Platform.pathSeparator}ai-cache.json',
    );
    cache.writeAsStringSync(
      jsonEncode(<String, String>{
        'summarise|cap-1|gemini-2.5-flash': 'An article about Bayes.',
      }),
    );

    final Assistant reopened = await Assistant.open(dir);
    expect(
      reopened.remembered('summarise', 'cap-1'),
      'An article about Bayes.',
    );

    await reopened.forget();

    expect(reopened.setup, isNull);
    expect(await reopened.ready, isFalse);
    expect(reopened.remembered('summarise', 'cap-1'), isNull);
    expect(
      cache.existsSync(),
      isFalse,
      reason: 'answers were paid for with a key that has just been withdrawn',
    );
  });
}
