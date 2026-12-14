import 'dart:convert';

import 'ai_provider.dart';

/// A BYO-key [AiProvider] that talks to any OpenAI/Anthropic-compatible
/// `/chat/completions` endpoint.
///
/// The actual bytes-on-the-wire are delegated to an injected [AiTransport], so
/// this class stays pure Dart and fully unit-testable: tests pass a fake
/// transport, the app passes a real `HttpClient`-backed one. This is the *only*
/// provider that can cause data to leave the device, and only with a key the
/// user explicitly supplied.
///
/// The host bounds and authenticates HTTP requests. Provider error bodies
/// and transport exceptions must stay out of diagnostics.
class HttpChatAiProvider implements AiProvider {
  const HttpChatAiProvider({required this.config, required this.transport});

  final AiProviderConfig config;
  final AiTransport transport;

  @override
  bool get isEnabled => config.hasKey;

  @override
  String? get modelId => config.model;

  @override
  Future<String> generate(AiRequest request) async {
    if (!isEnabled) {
      throw const AiGenerationException(
        'No API key/base URL configured for the AI provider.',
      );
    }
    final String text;
    try {
      text = await transport(request, config);
    } catch (_) {
      throw const AiGenerationException('AI request failed.');
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.contains(config.apiKey.trim())) {
      throw const AiGenerationException('Invalid provider response.');
    }
    return trimmed;
  }

  /// Builds the JSON request body for an OpenAI-compatible chat endpoint.
  ///
  /// Exposed (static) so transports and tests can share one canonical
  /// serialization rather than re-deriving the schema.
  static Map<String, Object?> buildRequestBody(
    AiRequest request,
    AiProviderConfig config,
  ) {
    return <String, Object?>{
      'model': request.model.isNotEmpty ? request.model : config.model,
      'temperature': request.temperature,
      'max_tokens': request.maxTokens,
      'messages': request.messages
          .map((message) => message.toJson())
          .toList(growable: false),
    };
  }

  /// Parses the assistant text out of an OpenAI-compatible chat response.
  ///
  /// Tolerant of both OpenAI (`choices[0].message.content`) and Anthropic
  /// (`content[0].text`) response shapes so one provider class spans both.
  /// Throws [AiGenerationException] when no text can be found.
  static String parseResponseBody(String body) {
    final Object? decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      throw const AiGenerationException('Malformed provider response.');
    }
    if (decoded is! Map<String, Object?>) {
      throw const AiGenerationException('Unexpected provider response shape.');
    }
    if (decoded['error'] != null) {
      throw const AiGenerationException('Provider reported an error.');
    }

    // OpenAI-style: { choices: [ { message: { content } } ] }
    final choices = decoded['choices'];
    if (choices is List && choices.isNotEmpty) {
      final first = choices.first;
      if (first is Map) {
        final message = first['message'];
        if (message is Map && message['content'] is String) {
          return message['content'] as String;
        }
        if (first['text'] is String) {
          return first['text'] as String;
        }
      }
    }

    // Anthropic-style: { content: [ { type: text, text } ] }
    final content = decoded['content'];
    if (content is List && content.isNotEmpty) {
      final buffer = StringBuffer();
      for (final part in content) {
        if (part is Map && part['text'] is String) {
          buffer.write(part['text']);
        }
      }
      if (buffer.isNotEmpty) return buffer.toString();
    }

    throw const AiGenerationException(
      'Could not find a completion in the provider response.',
    );
  }
}
