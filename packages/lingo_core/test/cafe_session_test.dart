// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:test/test.dart';

void main() {
  const inputs = <String>[
    'An iced latte, please.',
    'No sugar, please.',
    'Thanks.',
  ];

  test('a cafe opening replays and reruns identically', () async {
    final root = findRepoRoot();
    final temp = Directory.systemTemp.createTempSync('lingo-cafe');
    final logFile = File('${temp.path}/cafe.jsonl');
    final prompts = PromptManifest.load(
      Directory(joinPath(root.path, const ['prompts'])),
    );
    final turnPrompt = prompts.require('turn', '0.1.0');
    final script = CafeScript(
      repoRoot: root,
      turnPrompt: turnPrompt,
      analysisPrompt: prompts.require('turn_analysis', '0.1.0'),
    );
    final recording = _RecordingProvider(
      MockProvider(respond: script.respond, chunkSize: 8),
    );
    final session = CafeSession(
      provider: recording,
      schemas: SchemaCatalog.fromDirectory(
        Directory(
          joinPath(root.path, const ['packages', 'lingo_protocol', 'schema']),
        ),
      ),
      turnPrompt: turnPrompt,
      analysisPrompt: prompts.require('turn_analysis', '0.1.0'),
      ids: TurnIds(CafeSession.defaultSeed),
      log: SessionLog(logFile),
      chunkSize: 8,
      seed: CafeSession.defaultSeed,
    );

    await session.runInputs(inputs);
    final text = logFile.readAsStringSync();
    final records = parseJsonl(text);
    final turns = records
        .where((record) => record['record'] == 'turn')
        .toList();

    expect(turns, hasLength(4));
    expect(replayTranscript(text), session.transcript);
    expect(session.transcript, contains('Mika [smile]:'));
    expect(session.transcript, contains('1. An iced latte, please.'));
    expect(session.transcript, contains('The poster by the door is gone.'));
    expect(session.transcript, contains('这一场到这里。'));
    for (final banned in const ['分数', '等级', '错题', 'grammar', 'score']) {
      expect(session.transcript.toLowerCase(), isNot(contains(banned)));
    }

    for (final turn in turns) {
      expect(turn['prompt_id'], 'turn');
      expect(turn['prompt_version'], '0.1.0');
      final chunks = turn['chunks'] as List;
      expect(chunks.length, greaterThan(1));
      final raw = StringBuffer();
      for (var i = 0; i < chunks.length; i++) {
        final chunk = chunks[i] as Map;
        expect(chunk['index'], i);
        raw.write(chunk['text']);
      }
      expect(jsonDecode(raw.toString()), turn['turn_output']);
      final validation = turn['validation'] as Map;
      expect(validation['ok'], isTrue);
      expect(validation['attempts'], 1);
      final analysis = turn['analysis'] as Map;
      expect(analysis['prompt_id'], 'turn_analysis');
      expect(analysis['prompt_version'], '0.1.0');
      expect((analysis['validation'] as Map)['ok'], isTrue);
    }

    expect(recording.requests.first.messages.first.content, contains('星猫咖馆'));
    expect(
      recording.requests.map((request) => request.playerInput),
      containsAll(inputs),
    );

    final rerun = File('${temp.path}/rerun.jsonl');
    await rerunCafeLog(source: logFile, destination: rerun, repoRoot: root);
    expect(rerun.readAsStringSync(), text);
  });

  test('an in-memory bundle matches the filesystem mock', () async {
    final root = findRepoRoot();
    final temp = Directory.systemTemp.createTempSync('lingo-cafe-mem');
    final logFile = File('${temp.path}/cafe.jsonl');
    final fileSession = CafeSession.mock(repoRoot: root, logFile: logFile);
    await fileSession.runInputs(inputs);

    final promptDir = Directory(joinPath(root.path, const ['prompts']));
    final prompts = PromptManifest.parse(
      manifestSource: File(joinPath(promptDir.path, const ['manifest.json']))
          .readAsStringSync(),
      readSource: (relative) {
        return File(joinPath(promptDir.path, relative.split('/')))
            .readAsStringSync();
      },
      pathOf: (relative) => joinPath(promptDir.path, relative.split('/')),
    );
    final schemaDir = Directory(
      joinPath(root.path, const ['packages', 'lingo_protocol', 'schema']),
    );
    final schemas = <String, Map<String, dynamic>>{};
    for (final entity in schemaDir.listSync()) {
      if (entity is! File || !entity.path.endsWith('.schema.json')) continue;
      final name = entity.uri.pathSegments.last;
      const suffix = '.schema.json';
      final contract = name.substring(0, name.length - suffix.length);
      final decoded = jsonDecode(entity.readAsStringSync());
      schemas[contract] = (decoded as Map).cast<String, dynamic>();
    }
    Map<String, dynamic> example(String name) {
      final file = File(
        joinPath(root.path, [
          'packages',
          'lingo_protocol',
          'examples',
          'turn_output',
          name,
        ]),
      );
      return (jsonDecode(file.readAsStringSync()) as Map)
          .cast<String, dynamic>();
    }

    final memory = CafeSession.mockBundle(
      prompts: prompts,
      schemas: SchemaCatalog.fromMaps(schemas),
      opening: example('valid_cafe_opening.json'),
      remembered: example('valid_cafe_order_remembered.json'),
    );
    await memory.runInputs(inputs);
    expect(memory.transcript, fileSession.transcript);
    expect(memory.log.text, logFile.readAsStringSync());
  });
}

class _RecordingProvider implements ModelProvider {
  _RecordingProvider(this.inner);

  final ModelProvider inner;
  final requests = <ChatRequest>[];

  @override
  String get name => inner.name;

  @override
  ProviderCaps get caps => inner.caps;

  @override
  Stream<LlmChunk> chat(ChatRequest request) {
    requests.add(request);
    return inner.chat(request);
  }
}
