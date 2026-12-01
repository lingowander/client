// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'model_provider.dart';

/// OpenAI-compatible chat completions with `stream: true`.
///
/// [baseUrl] is required. There is no default host, so constructing this
/// provider does not contact a vendor. Tests point it at a local server.
class OpenAiCompatibleProvider implements ModelProvider {
  OpenAiCompatibleProvider({
    required this.baseUrl,
    required this.apiKey,
    required this.model,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final Uri baseUrl;
  final String apiKey;
  final String model;
  final HttpClient _client;

  @override
  String get name => 'openai_compatible';

  @override
  ProviderCaps get caps => const ProviderCaps(streaming: true);

  Uri get completionsUri {
    var path = baseUrl.path;
    if (path.endsWith('/')) path = path.substring(0, path.length - 1);
    return baseUrl.replace(path: '$path/chat/completions');
  }

  @override
  Stream<LlmChunk> chat(ChatRequest request) async* {
    final httpRequest = await _client.postUrl(completionsUri);
    httpRequest.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
    httpRequest.headers.contentType = ContentType.json;
    httpRequest.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
    httpRequest.write(
      jsonEncode({
        'model': model,
        'stream': true,
        'messages': [
          for (final message in request.messages)
            {'role': message.role, 'content': message.content},
        ],
      }),
    );
    final response = await httpRequest.close();
    if (response.statusCode != HttpStatus.ok) {
      final body = await utf8.decoder.bind(response).join();
      final clipped = body.length > 500 ? body.substring(0, 500) : body;
      throw ModelProviderException('HTTP ${response.statusCode}: $clipped');
    }
    var index = 0;
    await for (final text in openAiDeltaContents(response)) {
      yield LlmChunk(index, text);
      index += 1;
    }
  }

  void close() {
    _client.close(force: true);
  }
}

/// Yields `delta.content` strings from an OpenAI chat-completions SSE body.
Stream<String> openAiDeltaContents(Stream<List<int>> bytes) async* {
  final pending = StringBuffer();
  final data = <String>[];
  await for (final piece in utf8.decoder.bind(bytes)) {
    pending.write(piece);
    final text = pending.toString();
    var start = 0;
    for (var i = 0; i < text.length; i++) {
      if (text[i] != '\n') continue;
      var line = text.substring(start, i);
      if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
      start = i + 1;
      final content = _consumeSseLine(line, data);
      if (content == _sseDone) return;
      if (content is String) yield content;
    }
    pending
      ..clear()
      ..write(text.substring(start));
  }
  if (pending.isNotEmpty) {
    final content = _consumeSseLine(pending.toString(), data);
    if (content == _sseDone) return;
    if (content is String) yield content;
  }
  if (data.isNotEmpty) {
    final content = _eventContent(data);
    data.clear();
    if (content == _sseDone) return;
    if (content is String) yield content;
  }
}

const _sseDone = Object();

Object? _consumeSseLine(String line, List<String> data) {
  if (line.isEmpty) {
    if (data.isEmpty) return null;
    final content = _eventContent(data);
    data.clear();
    return content;
  }
  if (line.startsWith(':')) return null;
  if (line.startsWith('data:')) {
    var value = line.substring(5);
    if (value.startsWith(' ')) value = value.substring(1);
    data.add(value);
  }
  return null;
}

Object? _eventContent(List<String> dataLines) {
  final data = dataLines.join('\n');
  if (data == '[DONE]') return _sseDone;
  final decoded = jsonDecode(data);
  if (decoded is! Map) return null;
  final error = decoded['error'];
  if (error != null) {
    throw ModelProviderException('model error: $error');
  }
  final choices = decoded['choices'];
  if (choices is! List || choices.isEmpty) return null;
  final first = choices.first;
  if (first is! Map) return null;
  final delta = first['delta'];
  if (delta is! Map) return null;
  final content = delta['content'];
  if (content is! String || content.isEmpty) return null;
  return content;
}
