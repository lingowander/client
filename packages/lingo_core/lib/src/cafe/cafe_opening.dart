// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import '../ids.dart';
import '../log/replay.dart';
import '../log/session_log.dart';
import '../orchestration/model_caller.dart';
import '../orchestration/turn_runner.dart';
import '../prompts/prompt_manifest.dart';
import '../provider/mock_provider.dart';
import '../provider/model_provider.dart';
import '../render.dart';
import '../repo.dart';
import '../schema/schema_catalog.dart';
import '../task_type.dart';

/// Text session for the cafe opening. The mock script is keyed by turn index,
/// so the same inputs and seed always yield the same log.
class CafeSession {
  CafeSession({
    required ModelProvider provider,
    required SchemaCatalog schemas,
    required this.turnPrompt,
    required this.analysisPrompt,
    required this.ids,
    required this.log,
    required this.chunkSize,
    this.providerName = 'mock',
    this.seed = defaultSeed,
  }) : _runner = TurnRunner(
         caller: ModelCaller(provider: provider),
         schemas: schemas,
       );

  static const sceneId = 's_0042';
  static const defaultSeed = 1;
  static const pairSrc = 'zh';
  static const pairTgt = 'en';

  final PromptTemplate turnPrompt;
  final PromptTemplate analysisPrompt;
  final TurnIds ids;
  final SessionLog log;
  final int chunkSize;
  final String providerName;
  final int seed;

  final TurnRunner _runner;
  final List<Map<String, dynamic>> records = [];
  final List<String> _history = [];
  int _turnIndex = 0;
  bool _started = false;
  bool _ended = false;

  factory CafeSession.mock({
    required Directory repoRoot,
    required File logFile,
    int seed = defaultSeed,
    int chunkSize = 24,
  }) {
    final prompts = PromptManifest.load(
      Directory(joinPath(repoRoot.path, const ['prompts'])),
    );
    final turnPrompt = prompts.require('turn', '0.1.0');
    final analysisPrompt = prompts.require('turn_analysis', '0.1.0');
    final script = CafeScript(
      repoRoot: repoRoot,
      turnPrompt: turnPrompt,
      analysisPrompt: analysisPrompt,
    );
    return CafeSession(
      provider: MockProvider(respond: script.respond, chunkSize: chunkSize),
      schemas: SchemaCatalog.fromDirectory(
        Directory(
          joinPath(repoRoot.path, const [
            'packages',
            'lingo_protocol',
            'schema',
          ]),
        ),
      ),
      turnPrompt: turnPrompt,
      analysisPrompt: analysisPrompt,
      ids: TurnIds(seed),
      log: SessionLog(logFile),
      chunkSize: chunkSize,
      seed: seed,
    );
  }

  /// Same mock scene as [CafeSession.mock], fed from strings instead of a
  /// checkout. The phone has no repository directory.
  factory CafeSession.mockBundle({
    required PromptManifest prompts,
    required SchemaCatalog schemas,
    required Map<String, dynamic> opening,
    required Map<String, dynamic> remembered,
    SessionLog? log,
    int seed = defaultSeed,
    int chunkSize = 24,
  }) {
    final turnPrompt = prompts.require('turn', '0.1.0');
    final analysisPrompt = prompts.require('turn_analysis', '0.1.0');
    final script = CafeScript.examples(
      turnPrompt: turnPrompt,
      analysisPrompt: analysisPrompt,
      opening: opening,
      remembered: remembered,
    );
    return CafeSession(
      provider: MockProvider(respond: script.respond, chunkSize: chunkSize),
      schemas: schemas,
      turnPrompt: turnPrompt,
      analysisPrompt: analysisPrompt,
      ids: TurnIds(seed),
      log: log ?? SessionLog.memory(),
      chunkSize: chunkSize,
      seed: seed,
    );
  }

  /// Plays the opening beat. Mika speaks before the player types.
  Future<PlayedTurn> open() {
    _ensureStarted();
    return _play('');
  }

  Future<PlayedTurn> submit(String playerInput) {
    _ensureStarted();
    return _play(playerInput);
  }

  Future<void> runInputs(List<String> inputs) async {
    var played = await open();
    var used = 0;
    while (!played.resolved) {
      if (used >= inputs.length) {
        await finish('incomplete');
        throw StateError('咖馆开局在输入用完时还没有收束');
      }
      played = await submit(inputs[used]);
      used += 1;
    }
    await finish('resolved');
  }

  Future<void> finish(String reason) async {
    if (_ended) return;
    _ended = true;
    final turns = records.where((record) => record['record'] == 'turn').length;
    final end = {'record': 'session_end', 'reason': reason, 'turns': turns};
    log.write(end);
    records.add(end);
    await log.close();
  }

  Future<void> close() => log.close();

  String get transcript => transcriptFromRecords(records);

  void _ensureStarted() {
    if (_started) return;
    _started = true;
    log.open();
    final start = <String, dynamic>{
      'record': 'session_start',
      'session_id': ids.next(),
      'scene_id': sceneId,
      'provider': providerName,
      'seed': seed,
      'chunk_size': chunkSize,
      'pair': {'src': pairSrc, 'tgt': pairTgt},
      'prompt_id': turnPrompt.promptId,
      'prompt_version': turnPrompt.promptVersion,
    };
    log.write(start);
    records.add(start);
  }

  Future<PlayedTurn> _play(String playerInput) async {
    if (_ended) {
      throw StateError('session already finished');
    }
    final turnId = ids.next();
    final index = _turnIndex;
    CompletionRecord turn;
    try {
      turn = await _runner.complete(
        _context(
          taskType: TaskType.turn,
          contract: 'turn_output',
          prompt: turnPrompt,
          turnId: turnId,
          turnIndex: index,
          playerInput: playerInput,
        ),
      );
    } on SchemaValidationException catch (error) {
      _writeTurn(index, playerInput, error.record, null);
      await finish('validation_failed');
      rethrow;
    }

    CompletionRecord analysis;
    try {
      analysis = await _runner.complete(
        _context(
          taskType: TaskType.turnAnalysis,
          contract: 'turn_analysis',
          prompt: analysisPrompt,
          turnId: turnId,
          turnIndex: index,
          playerInput: playerInput,
        ),
      );
    } on SchemaValidationException catch (error) {
      _writeTurn(index, playerInput, turn, error.record);
      await finish('validation_failed');
      rethrow;
    }

    final output = turn.output;
    if (output == null) {
      throw StateError('validated turn is missing turn_output');
    }
    _turnIndex += 1;
    if (playerInput.isNotEmpty) {
      _history.add('player: $playerInput');
    }
    final lines = output['lines'];
    if (lines is List) {
      for (final line in lines) {
        if (line is Map && line['text'] is String) {
          _history.add('npc: ${line['text']}');
        }
      }
    }
    final npc = renderNpc(output);
    final record = _writeTurn(index, playerInput, turn, analysis);
    return PlayedTurn(
      output: output,
      display: npc,
      resolved: isResolved(output),
      playerInput: playerInput,
      record: record,
    );
  }

  TurnContext _context({
    required TaskType taskType,
    required String contract,
    required PromptTemplate prompt,
    required String turnId,
    required int turnIndex,
    required String playerInput,
  }) {
    return TurnContext(
      taskType: taskType,
      contract: contract,
      turnId: turnId,
      turnIndex: turnIndex,
      playerInput: playerInput,
      prompt: prompt,
      sceneId: sceneId,
      pairSrc: pairSrc,
      pairTgt: pairTgt,
      history: List<String>.of(_history),
    );
  }

  Map<String, dynamic> _writeTurn(
    int index,
    String playerInput,
    CompletionRecord turn,
    CompletionRecord? analysis,
  ) {
    final record = <String, dynamic>{
      'record': 'turn',
      'turn_index': index,
      'turn_id': turn.turnId,
      'player_input': playerInput,
      'prompt_id': turn.promptId,
      'prompt_version': turn.promptVersion,
      'chunks': [
        for (final chunk in turn.chunks)
          {'index': chunk.index, 'text': chunk.text},
      ],
      'turn_output': turn.output,
      'validation': turn.validationJson(),
      'attempt_log': [for (final attempt in turn.attemptLog) attempt.toJson()],
    };
    if (analysis != null) {
      record['analysis'] = {
        'prompt_id': analysis.promptId,
        'prompt_version': analysis.promptVersion,
        'chunks': [
          for (final chunk in analysis.chunks)
            {'index': chunk.index, 'text': chunk.text},
        ],
        'turn_analysis': analysis.output,
        'validation': analysis.validationJson(),
        'attempt_log': [
          for (final attempt in analysis.attemptLog) attempt.toJson(),
        ],
      };
    }
    log.write(record);
    records.add(record);
    return record;
  }
}

class PlayedTurn {
  const PlayedTurn({
    required this.output,
    required this.display,
    required this.resolved,
    required this.playerInput,
    required this.record,
  });

  final Map<String, dynamic> output;
  final String display;
  final bool resolved;
  final String playerInput;
  final Map<String, dynamic> record;
}

/// Deterministic cafe replies. Turns 0 and 2 start from the protocol examples
/// and then stamp the client turn id and this draft's prompt version.
class CafeScript {
  CafeScript({
    required Directory repoRoot,
    required this.turnPrompt,
    required this.analysisPrompt,
  }) : _opening = _readExample(repoRoot, 'valid_cafe_opening.json'),
       _remembered = _readExample(repoRoot, 'valid_cafe_order_remembered.json');

  CafeScript.examples({
    required this.turnPrompt,
    required this.analysisPrompt,
    required this._opening,
    required this._remembered,
  });

  final PromptTemplate turnPrompt;
  final PromptTemplate analysisPrompt;
  final Map<String, dynamic> _opening;
  final Map<String, dynamic> _remembered;

  String respond(ChatRequest request) {
    if (request.taskType == TaskType.turnAnalysis) {
      return jsonEncode(_analysis(request));
    }
    if (request.taskType != TaskType.turn) {
      throw ModelProviderException('咖馆脚本没有 ${request.taskType.wire} 的回复');
    }
    final output = _turn(request.turnIndex);
    output['turn_id'] = request.turnId;
    final meta = output['meta'];
    if (meta is Map) {
      meta['prompt_id'] = turnPrompt.promptId;
      meta['prompt_version'] = turnPrompt.promptVersion;
    }
    return jsonEncode(output);
  }

  Map<String, dynamic> _turn(int index) {
    switch (index) {
      case 0:
        return _copy(_opening);
      case 1:
        return _specialRequest();
      case 2:
        return _copy(_remembered);
      default:
        return _closing();
    }
  }

  /// `turn_analysis.evidence_span` 的 maxLength。按 Unicode 码点计，与 schema 校验相同。
  static const _evidenceSpanMaxRunes = 400;

  /// 观察只摘原话片段。整句仍写在日志的 player_input 里，不放进 evidence_span。
  String _evidenceSpan(String input) {
    final runes = input.runes;
    if (runes.length <= _evidenceSpanMaxRunes) return input;
    return String.fromCharCodes(runes.take(_evidenceSpanMaxRunes));
  }

  Map<String, dynamic> _analysis(ChatRequest request) {
    final input = request.playerInput;
    final observations = <Map<String, dynamic>>[];
    if (input.isNotEmpty) {
      observations.add({
        'kind': 'lexical',
        'descriptor': 'heard_phrase',
        'evidence_span': _evidenceSpan(input),
        'severity': 0.2,
      });
    }
    return {
      'schema_name': 'turn_analysis',
      'schema_version': 0,
      'turn_id': request.turnId,
      'pair': {'src': CafeSession.pairSrc, 'tgt': CafeSession.pairTgt},
      'intent_success': true,
      'observations': observations,
      'level_evidence': {'production': 0.4, 'comprehension': 0.5},
      'engagement_signals': {
        'turn_length': input.runes.length,
        'choice_diversity': 0,
      },
      'analysis_confidence': 0.7,
    };
  }

  Map<String, dynamic> _specialRequest() {
    return {
      'schema_name': 'turn_output',
      'schema_version': 0,
      'turn_id': '00000000-0000-4000-8000-000000000000',
      'pair': {'src': 'zh', 'tgt': 'en'},
      'speaker': 'npc_mika',
      'lines': [
        {
          'line_id': 'l1',
          'lang': 'en',
          'text': 'An iced latte. Do you want anything else with it?',
          'expression': 'smile',
        },
      ],
      'choices': [
        {
          'id': 'c1',
          'lang': 'en',
          'text': 'No sugar, please.',
          'intent': 'no_sugar',
        },
        {
          'id': 'c2',
          'lang': 'en',
          'text': 'With oat milk, please.',
          'intent': 'oat_milk',
        },
      ],
      'input_mode_hint': 'word_choice',
      'scene_state': {
        'beat_id': 'b2',
        'next_beat_hint': 'b3',
        'goal_progress': 'advancing',
        'tension': 0.3,
      },
      'memory_notes': [
        {
          'kind': 'fact',
          'text': 'The order started as an iced latte.',
          'entities': ['npc_mika'],
          'confidence': 0.5,
        },
      ],
      'meta': {'prompt_id': 'turn', 'prompt_version': '0.1.0'},
    };
  }

  Map<String, dynamic> _closing() {
    return {
      'schema_name': 'turn_output',
      'schema_version': 0,
      'turn_id': '00000000-0000-4000-8000-000000000000',
      'pair': {'src': 'zh', 'tgt': 'en'},
      'speaker': 'npc_mika',
      'lines': [
        {
          'line_id': 'l1',
          'lang': 'en',
          'text':
              "I'll keep the window seat for you. Come back whenever you like.",
          'expression': 'smile',
        },
      ],
      'input_mode_hint': 'typing',
      'scene_state': {
        'beat_id': 'b4',
        'goal_progress': 'resolved',
        'tension': 0.2,
      },
      'memory_notes': [
        {
          'kind': 'fact',
          'text': 'Mika kept the window seat for the player.',
          'entities': ['npc_mika'],
          'confidence': 0.8,
        },
      ],
      'meta': {'prompt_id': 'turn', 'prompt_version': '0.1.0'},
    };
  }

  Map<String, dynamic> _copy(Map<String, dynamic> template) {
    return (jsonDecode(jsonEncode(template)) as Map).cast<String, dynamic>();
  }

  static Map<String, dynamic> _readExample(Directory root, String name) {
    final file = File(
      joinPath(root.path, [
        'packages',
        'lingo_protocol',
        'examples',
        'turn_output',
        name,
      ]),
    );
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('${file.path} is not a JSON object');
    }
    return decoded;
  }
}

/// Reads player inputs back out of a log and plays the mock scene again.
Future<File> rerunCafeLog({
  required File source,
  required File destination,
  Directory? repoRoot,
}) async {
  final records = parseJsonl(source.readAsStringSync());
  Map<String, dynamic>? start;
  final inputs = <String>[];
  for (final record in records) {
    if (record['record'] == 'session_start') start = record;
    if (record['record'] == 'turn') {
      final index = record['turn_index'];
      final player = record['player_input'];
      // Turn 0 is the opening and has no player line. Later turns keep blank
      // input, including consecutive empty lines, so the rerun takes the same
      // number of steps.
      if (player is String && index is int && index > 0) {
        inputs.add(player);
      }
    }
  }
  if (start == null) {
    throw FormatException('log is missing session_start');
  }
  final seed = start['seed'];
  final chunkSize = start['chunk_size'];
  if (seed is! int || chunkSize is! int) {
    throw FormatException('log is missing seed or chunk_size');
  }
  final session = CafeSession.mock(
    repoRoot: repoRoot ?? findRepoRoot(),
    logFile: destination,
    seed: seed,
    chunkSize: chunkSize,
  );
  try {
    await session.runInputs(inputs);
  } finally {
    await session.close();
  }
  return destination;
}
