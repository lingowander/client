// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_protocol/lingo_protocol.dart';
import 'package:test/test.dart';

void main() {
  final root = _packageRoot();
  final examples = Directory('${root.path}/examples');

  for (final entity in examples.listSync()) {
    if (entity is! Directory) {
      continue;
    }
    final schemaName = _baseName(entity.path);
    for (final file in entity.listSync().whereType<File>()) {
      final fileName = _baseName(file.path);
      if (!fileName.endsWith('.json')) {
        continue;
      }
      final label = '$schemaName/$fileName';
      if (fileName.startsWith('valid_')) {
        test('$label round-trips through Dart', () {
          final original = jsonDecode(file.readAsStringSync()) as Object;
          final typed = _decode(schemaName, original);
          final encoded = _encode(typed);
          expect(_jsonEqual(original, encoded), isTrue, reason: label);
          expect(_decode(schemaName, encoded), typed);
          expect(_schemaNameOf(typed), schemaName);
        });
      } else if (fileName.startsWith('invalid_')) {
        test('$label is rejected', () {
          final original = jsonDecode(file.readAsStringSync()) as Object;
          expect(
            () => _decode(schemaName, original),
            throwsA(isA<LingoProtocolException>()),
          );
        });
      }
    }
  }

  test('schema_name const rejects another contract in the shared enum', () {
    final original = jsonDecode(
      File('${root.path}/examples/turn_output/invalid_schema_name.json')
          .readAsStringSync(),
    ) as Object;
    final error = _rejection(() => TurnOutput.fromJson(original));
    expect(error.path, '/schema_name');
    expect(error.message, contains('turn_output'));
    expect(error.message, contains('共享枚举'));
    expect(
      () => TurnOutput(
        schemaName: SchemaName.weaknessPlan,
        turnId: '00000000-0000-4000-8000-000000000010',
        pair: LangPair(src: 'zh', tgt: 'en'),
        speaker: 'npc_mika',
        lines: [
          TurnOutputLine(
            lineId: 'l1',
            lang: 'en',
            text: 'Hello.',
            expression: TurnOutputLineExpression.neutral,
          ),
        ],
        sceneState: TurnOutputSceneState(
          beatId: 'b1',
          goalProgress: TurnOutputSceneStateGoalProgress.advancing,
          tension: 0.2,
        ),
        meta: TurnOutputMeta(promptId: 'turn', promptVersion: '0.3.1'),
      ),
      throwsA(isA<LingoProtocolException>()),
    );
  });

  test('line text and line count stay inside the size caps', () {
    final original = jsonDecode(
      File('${root.path}/examples/turn_output/valid_cafe_opening.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final tooLong = jsonDecode(jsonEncode(original)) as Map<String, dynamic>;
    final lines = tooLong['lines'] as List<dynamic>;
    (lines.first as Map<String, dynamic>)['text'] = 'a' * 481;
    final lengthError = _rejection(() => TurnOutput.fromJson(tooLong));
    expect(lengthError.path, '/lines/0/text');
    expect(lengthError.message, contains('480'));

    final tooMany = jsonDecode(jsonEncode(original)) as Map<String, dynamic>;
    final many = tooMany['lines'] as List<dynamic>;
    while (many.length < 9) {
      many.add(jsonDecode(jsonEncode(many.first)));
    }
    final countError = _rejection(() => TurnOutput.fromJson(tooMany));
    expect(countError.path, '/lines');
    expect(countError.message, contains('8'));
  });

  test('unknown fields, JSON null, and list immutability are rejected', () {
    final original = jsonDecode(
      File('${root.path}/examples/turn_output/valid_cafe_opening.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final unknown = jsonDecode(jsonEncode(original)) as Map<String, dynamic>;
    unknown['extra_field'] = 'no';
    final unknownError = _rejection(() => TurnOutput.fromJson(unknown));
    expect(unknownError.message, contains('未知字段'));
    expect(unknownError.message, contains('extra_field'));

    final nulled = jsonDecode(jsonEncode(original)) as Map<String, dynamic>;
    final lines = nulled['lines'] as List<dynamic>;
    (lines.first as Map<String, dynamic>)['translation'] = null;
    final nullError = _rejection(() => TurnOutput.fromJson(nulled));
    expect(nullError.path, '/lines/0/translation');
    expect(nullError.message, contains('null'));

    final decoded = TurnOutput.fromJson(original);
    expect(
      () => decoded.lines.add(
        TurnOutputLine(
          lineId: 'lx',
          lang: 'en',
          text: 'More.',
          expression: TurnOutputLineExpression.neutral,
        ),
      ),
      throwsUnsupportedError,
    );
    final supplied = [
      TurnOutputLine(
        lineId: 'l1',
        lang: 'en',
        text: 'Hello.',
        expression: TurnOutputLineExpression.neutral,
      ),
    ];
    final built = TurnOutput(
      turnId: '00000000-0000-4000-8000-000000000010',
      pair: LangPair(src: 'zh', tgt: 'en'),
      speaker: 'npc_mika',
      lines: supplied,
      sceneState: TurnOutputSceneState(
        beatId: 'b1',
        goalProgress: TurnOutputSceneStateGoalProgress.advancing,
        tension: 0.2,
      ),
      meta: TurnOutputMeta(promptId: 'turn', promptVersion: '0.1.0'),
    );
    supplied.clear();
    expect(built.lines, hasLength(1));
    expect(() => built.lines.clear(), throwsUnsupportedError);
  });

  test('an integer field accepts 1.0 and stores it as an int', () {
    final original = jsonDecode(
      File('${root.path}/examples/turn_analysis/valid_zh_en_order.json')
          .readAsStringSync(),
    ) as Map<String, dynamic>;
    final signals = original['engagement_signals'] as Map<String, dynamic>;
    signals['turn_length'] = 1.0;
    final decoded = TurnAnalysis.fromJson(original);
    expect(decoded.engagementSignals.turnLength, 1);
    expect(decoded.engagementSignals.turnLength, isA<int>());

    signals['turn_length'] = 1.5;
    final error = _rejection(() => TurnAnalysis.fromJson(original));
    expect(error.path, '/engagement_signals/turn_length');
    expect(error.message, contains('整数'));
  });

  test(
    'translation stays optional and expression values come from the schema',
    () {
      final output = TurnOutput.fromJson(
        jsonDecode(
          File('${root.path}/examples/turn_output/valid_cafe_opening.json')
              .readAsStringSync(),
        ) as Object,
      );
      expect(output.lines[0].translation, isNotNull);
      expect(output.lines[1].translation, isNull);
      final encoded = output.toJson();
      final lines = encoded['lines'] as List<Object?>;
      final second = lines[1] as Map<Object?, Object?>;
      expect(second.containsKey('translation'), isFalse);
      final schema = jsonDecode(
        File('${root.path}/schema/turn_output.schema.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final lineSchema =
          (schema[r'$defs'] as Map<String, dynamic>)['TurnOutputLine']
              as Map<String, dynamic>;
      final expression =
          (lineSchema['properties'] as Map<String, dynamic>)['expression']
              as Map<String, dynamic>;
      expect(
        TurnOutputLineExpression.values.map((value) => value.wire).toList(),
        (expression['enum'] as List<dynamic>).cast<String>(),
      );
      final required = (lineSchema['required'] as List<dynamic>).cast<String>();
      expect(required.contains('translation'), isFalse);
      expect(
        () => TurnOutputLineExpression.fromWire('warm'),
        throwsA(isA<LingoProtocolException>()),
      );
    },
  );
}

Directory _packageRoot() {
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/schema/turn_output.schema.json').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('lingo_protocol package root not found');
    }
    dir = parent;
  }
}

String _baseName(String path) {
  return Uri.file(path).pathSegments.where((part) => part.isNotEmpty).last;
}

Object _decode(String schemaName, Object? json) {
  return switch (schemaName) {
    'turn_output' => TurnOutput.fromJson(json),
    'turn_analysis' => TurnAnalysis.fromJson(json),
    'weakness_plan' => WeaknessPlan.fromJson(json),
    _ => throw StateError(schemaName),
  };
}

Map<String, Object?> _encode(Object typed) {
  return switch (typed) {
    TurnOutput value => value.toJson(),
    TurnAnalysis value => value.toJson(),
    WeaknessPlan value => value.toJson(),
    _ => throw StateError(typed.runtimeType.toString()),
  };
}

String _schemaNameOf(Object typed) {
  return switch (typed) {
    TurnOutput value => value.schemaName.wire,
    TurnAnalysis value => value.schemaName.wire,
    WeaknessPlan value => value.schemaName.wire,
    _ => throw StateError(typed.runtimeType.toString()),
  };
}

LingoProtocolException _rejection(void Function() body) {
  try {
    body();
  } on LingoProtocolException catch (error) {
    return error;
  }
  fail('expected LingoProtocolException');
}

bool _jsonEqual(Object? left, Object? right) {
  if (left is num && right is num) {
    return left == right;
  }
  if (left is List && right is List) {
    if (left.length != right.length) {
      return false;
    }
    for (var i = 0; i < left.length; i++) {
      if (!_jsonEqual(left[i] as Object?, right[i] as Object?)) {
        return false;
      }
    }
    return true;
  }
  if (left is Map && right is Map) {
    if (left.length != right.length) {
      return false;
    }
    for (final key in left.keys) {
      if (!right.containsKey(key) ||
          !_jsonEqual(left[key] as Object?, right[key] as Object?)) {
        return false;
      }
    }
    return true;
  }
  return left == right;
}
