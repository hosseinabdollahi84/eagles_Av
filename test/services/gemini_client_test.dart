import 'package:eagles/services/gemini_client.dart';
import 'package:eagles/services/online_exception.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  Map<String, dynamic> reply(String text) => {
    'candidates': [
      {
        'content': {
          'parts': [
            {'text': text},
          ],
        },
      },
    ],
  };

  test('reads plain and fenced JSON', () {
    const json = '{"summary": "Looks fine.", "threat": 12}';
    for (final text in [json, '```json\n$json\n```', 'Here you go: $json']) {
      final result = GeminiClient.parse(reply(text));
      expect(result.summary, 'Looks fine.');
      expect(result.threat, 12);
    }
  });

  test('keeps the threat inside its range', () {
    expect(
      GeminiClient.parse(reply('{"summary": "x", "threat": 900}')).threat,
      100,
    );
  });

  test('skips the thinking part of an answer', () {
    final result = GeminiClient.parse({
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': '{"not": "this"}', 'thought': true},
              {'text': '{"summary": "Fine.", "threat": 3}'},
            ],
          },
        },
      ],
    });
    expect(result.summary, 'Fine.');
  });

  test('a blocked or broken answer is a clear failure', () {
    for (final body in <Map<String, dynamic>>[
      {},
      {
        'promptFeedback': {'blockReason': 'SAFETY'},
      },
      reply('I cannot help with that.'),
      reply('{"summary": "no score"}'),
    ]) {
      expect(() => GeminiClient.parse(body), throwsA(isA<OnlineException>()));
    }
  });

  test('sends the key in a header, never in the address', () async {
    final server = FakeServer(
      (_) => (200, reply('{"summary": "ok", "threat": 1}')),
    );
    await GeminiClient(server.dio, apiKey: 'secret').assess({'app': 'x'});
    final request = server.requests.single;
    expect(request.headers['x-goog-api-key'], 'secret');
    expect(request.uri.toString(), isNot(contains('secret')));
  });

  test('explains a wrong key', () async {
    final server = FakeServer((_) => (400, {'error': {}}));
    await expectLater(
      GeminiClient(server.dio, apiKey: 'bad').assess({}),
      throwsA(
        isA<OnlineException>().having(
          (e) => e.message,
          'message',
          'Gemini rejected the API key.',
        ),
      ),
    );
  });
}
