import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cgm_core/cgm_core.dart';

/// A concrete [AiTransport] for [HttpChatAiProvider], built on `dart:io`'s
/// [HttpClient] so the app needs no extra HTTP dependency.
///
/// This is the single place in the app that makes the outbound, user-opted-in
/// BYO-key request. It POSTs an OpenAI-compatible chat-completions
/// body and returns the parsed assistant text. All failures surface as
/// [AiGenerationException] so callers never crash.
class HttpAiTransport {
  HttpAiTransport({Duration? timeout})
    : _timeout = timeout ?? const Duration(seconds: 30);

  final Duration _timeout;

  Future<String> call(
    AiRequest request,
    AiProviderConfig config, {
    bool Function()? isAuthorized,
  }) async {
    void checkAuthorization() {
      if (isAuthorized != null && !isAuthorized()) {
        throw const AiGenerationException('AI settings changed.');
      }
    }

    checkAuthorization();
    final uri = resolveEndpoint(config.baseUrl);
    final body = HttpChatAiProvider.buildRequestBody(request, config);

    final client = HttpClient()..connectionTimeout = _timeout;
    try {
      final httpRequest = await client.postUrl(uri).timeout(_timeout);
      // Connection setup can outlive the originating settings page. Check
      // again before attaching either the credential or the summary.
      checkAuthorization();
      // A redirect could forward the API key and health summary to a different
      // origin. Provider endpoints are therefore required to answer directly.
      httpRequest.followRedirects = false;
      httpRequest.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json',
      );
      switch (config.authScheme) {
        case AiAuthScheme.bearer:
          httpRequest.headers.set(
            HttpHeaders.authorizationHeader,
            'Bearer ${config.apiKey}',
          );
        case AiAuthScheme.xApiKey:
          httpRequest.headers.set('x-api-key', config.apiKey);
          httpRequest.headers.set('anthropic-version', '2023-06-01');
      }
      httpRequest.add(utf8.encode(jsonEncode(body)));

      final response = await httpRequest.close().timeout(_timeout);
      checkAuthorization();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiGenerationException(_providerErrorMessage(response.statusCode));
      }
      final responseBody = await _readResponse(response).timeout(_timeout);
      checkAuthorization();
      // An untrusted provider may echo request headers. Never pass an
      // echoed credential to the local insight database or to error text.
      final String completion;
      try {
        completion = HttpChatAiProvider.parseResponseBody(responseBody);
      } on AiGenerationException {
        throw const AiGenerationException('Invalid provider response.');
      }
      // Bound the untrimmed assistant text. The generic provider trims
      // whitespace before the summary selector sees it.
      if (completion.length > 256 ||
          (config.apiKey.isNotEmpty && completion.contains(config.apiKey))) {
        throw const AiGenerationException('Invalid provider response.');
      }
      return completion;
    } on AiGenerationException {
      rethrow;
    } on TimeoutException {
      throw const AiGenerationException('AI request timed out.');
    } catch (_) {
      throw const AiGenerationException('AI request failed.');
    } finally {
      client.close(force: true);
    }
  }

  static String _providerErrorMessage(int statusCode) =>
      'Provider returned HTTP $statusCode.';

  // Count the bytes supplied by HttpClient after decompression. Length
  // headers alone cannot bound chunked or compressed responses.
  static Future<String> _readResponse(Stream<List<int>> response) async {
    final bytes = BytesBuilder();
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 64 * 1024) {
        throw const AiGenerationException('Invalid provider response.');
      }
      bytes.add(chunk);
    }
    return utf8.decode(bytes.takeBytes());
  }

  /// Use the same destination for validation, confirmation and transport.
  static Uri resolveEndpoint(String baseUrl) {
    final uri = Uri.tryParse(baseUrl.trim());
    if (uri == null ||
        !uri.isAbsolute ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const AiGenerationException(
        'AI base URL must be an absolute HTTPS URL without credentials, '
        'query parameters, or a fragment.',
      );
    }

    var normalizedPath = uri.path;
    while (normalizedPath.endsWith('/')) {
      normalizedPath = normalizedPath.substring(0, normalizedPath.length - 1);
    }

    // Allow callers to pass either a base (…/v1) or the full path.
    final endpointPath = normalizedPath.endsWith('/chat/completions')
        ? normalizedPath
        : '$normalizedPath/chat/completions';
    return uri.replace(path: endpointPath, query: null, fragment: null);
  }
}
