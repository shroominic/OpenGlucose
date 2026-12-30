import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:test/test.dart';

void main() {
  group('NullAiProvider', () {
    test('is disabled and never generates', () async {
      const provider = NullAiProvider();
      expect(provider.isEnabled, isFalse);
      expect(provider.modelId, isNull);
      expect(
        () => provider.generate(
          const AiRequest(messages: <AiMessage>[AiMessage.user('hi')]),
        ),
        throwsA(isA<AiGenerationException>()),
      );
    });
  });

  group('AiProviderConfig', () {
    test('hasKey requires both key and base URL', () {
      expect(const AiProviderConfig(baseUrl: '', apiKey: '').hasKey, isFalse);
      expect(
        const AiProviderConfig(baseUrl: 'https://x', apiKey: '  ').hasKey,
        isFalse,
      );
      expect(
        const AiProviderConfig(baseUrl: 'https://x', apiKey: 'sk-1').hasKey,
        isTrue,
      );
    });
  });

  group('HttpChatAiProvider', () {
    AiProviderConfig config() => const AiProviderConfig(
      baseUrl: 'https://api.example.com/v1',
      apiKey: 'sk-test',
      model: 'test-model',
    );

    test('reports enabled and model from config', () {
      final provider = HttpChatAiProvider(
        config: config(),
        transport: (_, _) async => 'ok',
      );
      expect(provider.isEnabled, isTrue);
      expect(provider.modelId, 'test-model');
    });

    test('returns trimmed transport text', () async {
      final provider = HttpChatAiProvider(
        config: config(),
        transport: (request, cfg) async {
          expect(cfg.apiKey, 'sk-test');
          expect(request.messages, isNotEmpty);
          return '  hello world  ';
        },
      );
      expect(await provider.generate(_req()), 'hello world');
    });

    test('throws when disabled (no key)', () async {
      final provider = HttpChatAiProvider(
        config: const AiProviderConfig(baseUrl: '', apiKey: ''),
        transport: (_, _) async => 'never',
      );
      expect(provider.isEnabled, isFalse);
      await expectLater(
        provider.generate(_req()),
        throwsA(isA<AiGenerationException>()),
      );
    });

    test('redacts transport failures, including raw causes', () async {
      final provider = HttpChatAiProvider(
        config: config(),
        transport: (_, _) async => throw Exception('network down'),
      );
      await expectLater(
        provider.generate(_req()),
        throwsA(
          isA<AiGenerationException>()
              .having((e) => e.cause, 'cause', isNull)
              .having(
                (e) => e.toString(),
                'diagnostic',
                isNot(contains('network down')),
              ),
        ),
      );
    });

    test('empty response is an error', () async {
      final provider = HttpChatAiProvider(
        config: config(),
        transport: (_, _) async => '   ',
      );
      await expectLater(
        provider.generate(_req()),
        throwsA(isA<AiGenerationException>()),
      );
    });

    test('buildRequestBody serializes OpenAI-compatible shape', () {
      final body = HttpChatAiProvider.buildRequestBody(_req(), config());
      expect(body['model'], 'gpt-4o-mini');
      expect(body['max_tokens'], isA<int>());
      final messages = body['messages'] as List;
      expect(messages.first, containsPair('role', 'system'));
      expect(messages.last, containsPair('role', 'user'));
    });

    test('parseResponseBody reads OpenAI choices shape', () {
      final body = jsonEncode({
        'choices': [
          {
            'message': {'role': 'assistant', 'content': 'from openai'},
          },
        ],
      });
      expect(HttpChatAiProvider.parseResponseBody(body), 'from openai');
    });

    test('parseResponseBody reads gateway text blocks', () {
      final body = jsonEncode({
        'content': [
          {'type': 'text', 'text': 'from anthropic'},
        ],
      });
      expect(HttpChatAiProvider.parseResponseBody(body), 'from anthropic');
    });

    test(
      'refused, ambiguous and interrupted responses cannot select metrics',
      () {
        const text = '["average","range"]';
        const answer = {'role': 'assistant', 'content': text};
        const choice = {'message': answer, 'finish_reason': 'stop'};
        const block = {'type': 'text', 'text': text};
        for (final response in [
          for (final reason in ['length', 'content_filter', 'tool_calls'])
            {
              'choices': [
                {...choice, 'finish_reason': reason},
              ],
            },
          for (final field in [
            {'refusal': 'private reason'},
            {'role': 'user'},
            {
              'tool_calls': [
                {'name': 'private tool'},
              ],
            },
            {
              'function_call': {'name': 'private function'},
            },
          ])
            {
              'choices': [
                {
                  'message': {...answer, ...field},
                },
              ],
            },
          {
            'choices': [choice, choice],
          },
          {
            'choices': [
              {...choice, 'text': text},
            ],
          },
          {
            'choices': [choice],
            'content': [block],
          },
          {
            'choices': [choice],
            'refusal': 'private reason',
          },
          {
            'content': [block],
            'stop_reason': 'refusal',
          },
          {
            'content': [
              block,
              {'type': 'tool_use'},
            ],
          },
        ]) {
          expect(
            () => HttpChatAiProvider.parseResponseBody(jsonEncode(response)),
            throwsA(
              isA<AiGenerationException>()
                  .having(
                    (e) => e.message,
                    'message',
                    'Invalid provider completion.',
                  )
                  .having((e) => e.cause, 'cause', isNull),
            ),
          );
        }
        expect(
          HttpChatAiProvider.parseResponseBody(
            jsonEncode({
              'choices': [choice],
            }),
          ),
          text,
        );
      },
    );

    test('parseResponseBody rejects an error even alongside choices', () {
      final body = jsonEncode({
        'error': {'message': 'invalid key'},
        'choices': [
          {'text': 'discard'},
        ],
      });
      expect(
        () => HttpChatAiProvider.parseResponseBody(body),
        throwsA(
          isA<AiGenerationException>().having(
            (e) => e.message,
            'message',
            isNot(contains('invalid key')),
          ),
        ),
      );
    });

    test(
      'a provider cannot echo the API key or throw it as a typed error',
      () async {
        for (final transport in <AiTransport>[
          (_, config) async => 'Bearer ${config.apiKey}',
          (_, config) async => throw AiGenerationException(config.apiKey),
        ]) {
          final provider = HttpChatAiProvider(
            config: config(),
            transport: transport,
          );
          await expectLater(
            provider.generate(_req()),
            throwsA(
              isA<AiGenerationException>()
                  .having(
                    (e) => e.toString(),
                    'diagnostic',
                    isNot(contains('sk-test')),
                  )
                  .having((e) => e.cause, 'cause', isNull),
            ),
          );
        }
        expect(
          const AiGenerationException('failed', cause: 'private').toString(),
          isNot(contains('private')),
        );
      },
    );

    test('parseResponseBody rejects malformed JSON', () {
      expect(
        () => HttpChatAiProvider.parseResponseBody('not json'),
        throwsA(isA<AiGenerationException>()),
      );
    });
  });
}

AiRequest _req() => const AiRequest(
  messages: <AiMessage>[AiMessage.system('sys'), AiMessage.user('hello')],
);
