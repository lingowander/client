// SPDX-License-Identifier: GPL-3.0-only

import '../task_type.dart';

/// One streamed piece of model text, in arrival order.
class LlmChunk {
  const LlmChunk(this.index, this.text);

  final int index;
  final String text;
}

/// What a provider can do today.
///
/// Audio, image, and embedding calls are not on this interface. The turn
/// loop only needs a streaming text completion.
class ProviderCaps {
  const ProviderCaps({
    required this.streaming,
    this.structuredOutput = false,
    this.maxContext,
  });

  final bool streaming;
  final bool structuredOutput;
  final int? maxContext;
}

class ChatMessage {
  const ChatMessage({required this.role, required this.content});

  final String role;
  final String content;
}

/// One model call. Story code builds this and passes it through the caller.
class ChatRequest {
  const ChatRequest({
    required this.taskType,
    required this.turnId,
    required this.attempt,
    required this.turnIndex,
    required this.playerInput,
    required this.messages,
  });

  final TaskType taskType;
  final String turnId;

  /// 1 for the first completion, 2 for the single repair retry.
  final int attempt;
  final int turnIndex;
  final String playerInput;
  final List<ChatMessage> messages;
}

/// Streaming text completion. Implementations must not read secrets from disk.
abstract class ModelProvider {
  String get name;
  ProviderCaps get caps;
  Stream<LlmChunk> chat(ChatRequest request);
}

class ModelProviderException implements Exception {
  ModelProviderException(this.message);

  final String message;

  @override
  String toString() => message;
}
