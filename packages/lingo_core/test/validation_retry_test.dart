// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:test/test.dart';

void main() {
  test('invalid output is repaired once', () async {
    final harness = _Harness();
    var turnAttempts = 0;
    final session = harness.session(
      respond: (request) {
        if (request.taskType == TaskType.turnAnalysis) {
          return harness.analysis(request.turnId, request.playerInput);
        }
        turnAttempts += 1;
        if (request.attempt == 1) return '{';
        expect(request.messages.last.content, contains('response is not JSON'));
        return harness.turn(request.turnId);
      },
    );

    final played = await session.open();
    expect(played.display, contains('Mika [smile]:'));
    expect(turnAttempts, 2);
    final turn = session.records.lastWhere(
      (record) => record['record'] == 'turn',
    );
    final validation = turn['validation'] as Map;
    expect(validation['ok'], isTrue);
    expect(validation['attempts'], 2);
    final attempts = turn['attempt_log'] as List;
    expect(attempts, hasLength(2));
    expect((attempts[0] as Map)['ok'], isFalse);
    expect((attempts[0] as Map)['chunks'], isNotEmpty);
    expect((attempts[1] as Map)['ok'], isTrue);
    await session.finish('resolved');
  });

  test('a second invalid output is logged and thrown', () async {
    final harness = _Harness();
    final session = harness.session(
      respond: (request) => '{"schema_name":"nope"}',
    );

    await expectLater(
      session.open(),
      throwsA(isA<SchemaValidationException>()),
    );
    final records = parseJsonl(harness.logFile.readAsStringSync());
    final turn = records.singleWhere((record) => record['record'] == 'turn');
    final validation = turn['validation'] as Map;
    expect(validation['ok'], isFalse);
    expect(validation['attempts'], 2);
    expect(validation['errors'], isNotEmpty);
    expect(turn['turn_output'], isNull);
    expect((turn['attempt_log'] as List), hasLength(2));
    expect(records.last['reason'], 'validation_failed');
  });
}

class _Harness {
  _Harness() {
    root = findRepoRoot();
    temp = Directory.systemTemp.createTempSync('lingo-retry');
    logFile = File('${temp.path}/session.jsonl');
    prompts = PromptManifest.load(
      Directory(joinPath(root.path, const ['prompts'])),
    );
    opening = jsonDecode(
      File(
        joinPath(root.path, const [
          'packages',
          'lingo_protocol',
          'examples',
          'turn_output',
          'valid_cafe_opening.json',
        ]),
      ).readAsStringSync(),
    ) as Map<String, dynamic>;
  }

  late final Directory root;
  late final Directory temp;
  late final File logFile;
  late final PromptManifest prompts;
  late final Map<String, dynamic> opening;

  CafeSession session({required String Function(ChatRequest request) respond}) {
    return CafeSession(
      provider: MockProvider(respond: respond, chunkSize: 5),
      schemas: SchemaCatalog.fromDirectory(
        Directory(
          joinPath(root.path, const ['packages', 'lingo_protocol', 'schema']),
        ),
      ),
      turnPrompt: prompts.require('turn', '0.1.0'),
      analysisPrompt: prompts.require('turn_analysis', '0.1.0'),
      ids: TurnIds(7),
      log: SessionLog(logFile),
      chunkSize: 5,
      seed: 7,
    );
  }

  String turn(String turnId) {
    final copy = jsonDecode(jsonEncode(opening)) as Map<String, dynamic>;
    copy['turn_id'] = turnId;
    final meta = copy['meta'] as Map;
    meta['prompt_id'] = 'turn';
    meta['prompt_version'] = '0.1.0';
    return jsonEncode(copy);
  }

  String analysis(String turnId, String playerInput) {
    return jsonEncode({
      'schema_name': 'turn_analysis',
      'schema_version': 0,
      'turn_id': turnId,
      'pair': {'src': 'zh', 'tgt': 'en'},
      'intent_success': true,
      'observations': <Object?>[],
      'level_evidence': {'production': 0.4, 'comprehension': 0.5},
      'engagement_signals': {
        'turn_length': playerInput.runes.length,
        'choice_diversity': 0,
      },
    });
  }
}
