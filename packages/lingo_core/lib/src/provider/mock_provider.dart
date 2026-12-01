// SPDX-License-Identifier: GPL-3.0-only

import 'model_provider.dart';

/// Offline provider. [respond] is a pure function of the request, and the
/// text is split into fixed-size rune chunks so the stream is deterministic.
class MockProvider implements ModelProvider {
  MockProvider({required this.respond, this.chunkSize = 24}) {
    if (chunkSize < 1) {
      throw ArgumentError.value(chunkSize, 'chunkSize', 'must be positive');
    }
  }

  final String Function(ChatRequest request) respond;
  final int chunkSize;

  @override
  String get name => 'mock';

  @override
  ProviderCaps get caps =>
      const ProviderCaps(streaming: true, structuredOutput: true);

  @override
  Stream<LlmChunk> chat(ChatRequest request) async* {
    final text = respond(request);
    final runes = text.runes.toList();
    var index = 0;
    for (var start = 0; start < runes.length; start += chunkSize) {
      final end = start + chunkSize < runes.length
          ? start + chunkSize
          : runes.length;
      yield LlmChunk(index, String.fromCharCodes(runes.sublist(start, end)));
      index += 1;
    }
  }
}
