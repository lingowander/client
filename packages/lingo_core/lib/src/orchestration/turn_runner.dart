// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';

import '../prompts/prompt_manifest.dart';
import '../provider/model_provider.dart';
import '../schema/schema_catalog.dart';
import '../task_type.dart';
import 'model_caller.dart';

/// One attempt's stream and validation result.
class AttemptRecord {
  const AttemptRecord({
    required this.attempt,
    required this.chunks,
    required this.ok,
    required this.errors,
  });

  final int attempt;
  final List<LlmChunk> chunks;
  final bool ok;
  final List<String> errors;

  Map<String, dynamic> toJson() => {
    'attempt': attempt,
    'chunks': [
      for (final chunk in chunks) {'index': chunk.index, 'text': chunk.text},
    ],
    'ok': ok,
    'errors': errors,
  };
}

/// The completion that was accepted, or the last failed attempt.
class CompletionRecord {
  const CompletionRecord({
    required this.taskType,
    required this.contract,
    required this.turnId,
    required this.promptId,
    required this.promptVersion,
    required this.chunks,
    required this.output,
    required this.ok,
    required this.attempts,
    required this.errors,
    required this.attemptLog,
  });

  final TaskType taskType;
  final String contract;
  final String turnId;
  final String promptId;
  final String promptVersion;
  final List<LlmChunk> chunks;
  final Map<String, dynamic>? output;
  final bool ok;
  final int attempts;
  final List<String> errors;
  final List<AttemptRecord> attemptLog;

  Map<String, dynamic> validationJson() => {
    'ok': ok,
    'attempts': attempts,
    'errors': errors,
  };
}

class SchemaValidationException implements Exception {
  SchemaValidationException(this.record);

  final CompletionRecord record;

  @override
  String toString() =>
      '模型输出校验失败（${record.contract}，已尝试 ${record.attempts} 次）：'
      '${record.errors.join('；')}';
}

class TurnContext {
  const TurnContext({
    required this.taskType,
    required this.contract,
    required this.turnId,
    required this.turnIndex,
    required this.playerInput,
    required this.prompt,
    required this.sceneId,
    required this.pairSrc,
    required this.pairTgt,
    required this.history,
  });

  final TaskType taskType;
  final String contract;
  final String turnId;
  final int turnIndex;
  final String playerInput;
  final PromptTemplate prompt;
  final String sceneId;
  final String pairSrc;
  final String pairTgt;
  final List<String> history;
}

/// Calls the model, validates the JSON against the contract schema, and
/// retries once with the validator errors when the output is rejected.
class TurnRunner {
  TurnRunner({required this.caller, required this.schemas});

  final ModelCaller caller;
  final SchemaCatalog schemas;

  static const maxAttempts = 2;

  Future<CompletionRecord> complete(TurnContext context) async {
    final attemptLog = <AttemptRecord>[];
    var previousRaw = '';
    var previousErrors = const <String>[];
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final request = ChatRequest(
        taskType: context.taskType,
        turnId: context.turnId,
        attempt: attempt,
        turnIndex: context.turnIndex,
        playerInput: context.playerInput,
        messages: _messages(
          context,
          attempt: attempt,
          errors: previousErrors,
          previousRaw: previousRaw,
        ),
      );
      final chunks = await _collect(caller.complete(request));
      final raw = chunks.map((chunk) => chunk.text).join();
      final errors = _validate(context, raw);
      final ok = errors.isEmpty;
      attemptLog.add(
        AttemptRecord(attempt: attempt, chunks: chunks, ok: ok, errors: errors),
      );
      if (ok) {
        final decoded = jsonDecode(raw);
        return CompletionRecord(
          taskType: context.taskType,
          contract: context.contract,
          turnId: context.turnId,
          promptId: context.prompt.promptId,
          promptVersion: context.prompt.promptVersion,
          chunks: chunks,
          output: (decoded as Map).cast<String, dynamic>(),
          ok: true,
          attempts: attempt,
          errors: const [],
          attemptLog: attemptLog,
        );
      }
      previousRaw = raw;
      previousErrors = errors;
    }
    final last = attemptLog.last;
    throw SchemaValidationException(
      CompletionRecord(
        taskType: context.taskType,
        contract: context.contract,
        turnId: context.turnId,
        promptId: context.prompt.promptId,
        promptVersion: context.prompt.promptVersion,
        chunks: last.chunks,
        output: null,
        ok: false,
        attempts: attemptLog.length,
        errors: last.errors,
        attemptLog: attemptLog,
      ),
    );
  }

  List<String> _validate(TurnContext context, String raw) {
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (error) {
      return ['response is not JSON: $error'];
    }
    if (decoded is! Map) {
      return ['response JSON must be an object'];
    }
    final output = decoded.cast<String, dynamic>();
    final errors = <String>[
      ...schemas.validate(context.contract, output),
      ..._echoErrors(context, output),
    ];
    if (errors.length > 20) {
      return [...errors.take(20), 'further errors omitted'];
    }
    return errors;
  }

  /// The schema cannot see which turn id or prompt we sent. Those checks
  /// sit beside the schema result and use the same one-retry policy.
  List<String> _echoErrors(TurnContext context, Map<String, dynamic> output) {
    final errors = <String>[];
    if (output['turn_id'] != context.turnId) {
      errors.add('turn_id must echo ${context.turnId}');
    }
    if (output['schema_name'] != context.contract) {
      errors.add('schema_name must be ${context.contract}');
    }
    if (context.contract == 'turn_output') {
      final meta = output['meta'];
      final promptId = meta is Map ? meta['prompt_id'] : null;
      final promptVersion = meta is Map ? meta['prompt_version'] : null;
      if (promptId != context.prompt.promptId ||
          promptVersion != context.prompt.promptVersion) {
        errors.add(
          'meta.prompt_id and meta.prompt_version must be '
          '${context.prompt.promptId} ${context.prompt.promptVersion}',
        );
      }
    }
    return errors;
  }

  List<ChatMessage> _messages(
    TurnContext context, {
    required int attempt,
    required List<String> errors,
    required String previousRaw,
  }) {
    final user = StringBuffer()
      ..writeln('task_type: ${context.taskType.wire}')
      ..writeln('contract: ${context.contract}')
      ..writeln('turn_id: ${context.turnId}')
      ..writeln('attempt: $attempt')
      ..writeln('prompt_id: ${context.prompt.promptId}')
      ..writeln('prompt_version: ${context.prompt.promptVersion}')
      ..writeln('scene_id: ${context.sceneId}')
      ..writeln('pair: {"src":"${context.pairSrc}","tgt":"${context.pairTgt}"}')
      ..writeln('turn_index: ${context.turnIndex}')
      ..writeln('player_input: ${context.playerInput}');
    if (context.history.isNotEmpty) {
      user.writeln('history:');
      for (final line in context.history) {
        user.writeln('- $line');
      }
    }
    if (attempt > 1) {
      user
        ..writeln('validation_errors:')
        ..writeln(errors.map((error) => '- $error').join('\n'))
        ..writeln('previous_output:')
        ..writeln(_clip(previousRaw));
    }
    return [
      ChatMessage(role: 'system', content: context.prompt.body),
      ChatMessage(role: 'user', content: user.toString()),
    ];
  }

  String _clip(String raw) {
    const limit = 4000;
    if (raw.runes.length <= limit) return raw;
    return '${String.fromCharCodes(raw.runes.take(limit))}\n…truncated';
  }

  Future<List<LlmChunk>> _collect(Stream<LlmChunk> stream) async {
    final chunks = <LlmChunk>[];
    await for (final chunk in stream) {
      if (chunk.index != chunks.length) {
        throw ModelProviderException(
          'token chunk ${chunk.index} arrived out of order',
        );
      }
      chunks.add(chunk);
    }
    return chunks;
  }
}
