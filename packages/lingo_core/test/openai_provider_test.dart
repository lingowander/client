// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:lingo_core/openai_provider.dart';
import 'package:test/test.dart';

void main() {
  test('sse chunks survive a split in the middle of a line', () async {
    const body =
        'data: {"choices":[{"delta":{"role":"assistant"}}]}\n\n'
        'data: {"choices":[{"delta":{"content":"{\\"ok\\":"}}]}\n\n'
        'data: {"choices":[{"delta":{"content":"true}"}}]}\n\n'
        'data: [DONE]\n\n';
    final bytes = utf8.encode(body);
    final pieces = <List<int>>[
      bytes.sublist(0, 11),
      bytes.sublist(11, 40),
      bytes.sublist(40),
    ];
    final contents = await openAiDeltaContents(Stream.fromIterable(pieces))
        .toList();
    expect(contents.join(), '{"ok":true}');
  });

  test('chat completions are streamed from a local server only', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    String? authorization;
    Map<String, dynamic>? requestBody;
    server.listen((request) async {
      authorization = request.headers.value(HttpHeaders.authorizationHeader);
      final raw = await utf8.decoder.bind(request).join();
      requestBody = jsonDecode(raw) as Map<String, dynamic>;
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
      );
      request.response.write(
        'data: ${jsonEncode({
          'choices': [
            {
              'delta': {'content': '{"a":'},
            },
          ],
        })}\n\n',
      );
      request.response.write(
        'data: ${jsonEncode({
          'choices': [
            {
              'delta': {'content': '1}'},
            },
          ],
        })}\n\n',
      );
      request.response.write('data: [DONE]\n\n');
      await request.response.close();
    });

    final provider = OpenAiCompatibleProvider(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}/v1'),
      apiKey: 'test-key',
      model: 'test-model',
    );
    addTearDown(() async {
      provider.close();
      await server.close(force: true);
    });

    final chunks = await provider
        .chat(
          const ChatRequest(
            taskType: TaskType.turn,
            turnId: '00000000-0000-4000-8000-000000000001',
            attempt: 1,
            turnIndex: 0,
            playerInput: '',
            messages: [
              ChatMessage(role: 'system', content: 'system'),
              ChatMessage(role: 'user', content: 'user'),
            ],
          ),
        )
        .toList();

    expect(authorization, 'Bearer test-key');
    expect(requestBody?['model'], 'test-model');
    expect(requestBody?['stream'], isTrue);
    expect(chunks.map((chunk) => chunk.index), [0, 1]);
    expect(chunks.map((chunk) => chunk.text).join(), '{"a":1}');
    expect(provider.completionsUri.path, endsWith('/v1/chat/completions'));
  });

  test('a non-200 response fails without echoing the api key', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.statusCode = 422;
      request.response.write('{"error":"bad request"}');
      await request.response.close();
    });
    final provider = OpenAiCompatibleProvider(
      baseUrl: Uri.parse('http://127.0.0.1:${server.port}/v1/'),
      apiKey: 'secret-test-key',
      model: 'test-model',
    );
    addTearDown(() async {
      provider.close();
      await server.close(force: true);
    });

    await expectLater(
      provider
          .chat(
            const ChatRequest(
              taskType: TaskType.turn,
              turnId: '00000000-0000-4000-8000-000000000001',
              attempt: 1,
              turnIndex: 0,
              playerInput: '',
              messages: [ChatMessage(role: 'user', content: 'hi')],
            ),
          )
          .toList(),
      throwsA(
        isA<ModelProviderException>().having(
          (error) => error.toString(),
          'message',
          allOf(contains('422'), isNot(contains('secret-test-key'))),
        ),
      ),
    );
  });
}
