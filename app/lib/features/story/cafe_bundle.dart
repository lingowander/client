// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:lingo_core/lingo_core.dart';

const _schemaNames = <String>[
  'common',
  'turn_output',
  'turn_analysis',
  'weakness_plan',
];

/// Opens the offline cafe scene from files bundled in the app.
///
/// The turn loop is [CafeSession.mockBundle]. Nothing here calls a model.
Future<CafeSession> openMockCafe() async {
  final manifestSource = await rootBundle.loadString(
    'assets/prompts/manifest.json',
  );
  final manifest = jsonDecode(manifestSource);
  if (manifest is! Map<String, dynamic>) {
    throw FormatException('提示词清单不是对象');
  }
  final entries = manifest['prompts'];
  if (entries is! List) {
    throw FormatException('提示词清单缺少 prompts');
  }
  final sources = <String, String>{};
  for (final entry in entries) {
    if (entry is! Map || entry['path'] is! String) {
      throw FormatException('提示词清单条目不完整');
    }
    final relative = entry['path'] as String;
    sources[relative] = await rootBundle.loadString('assets/prompts/$relative');
  }
  final prompts = PromptManifest.parse(
    manifestSource: manifestSource,
    readSource: (relative) {
      final source = sources[relative];
      if (source == null) {
        throw FormatException('缺少提示词 $relative');
      }
      return source;
    },
  );

  final schemas = <String, Map<String, dynamic>>{};
  for (final name in _schemaNames) {
    final text = await rootBundle.loadString('assets/schema/$name.schema.json');
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('$name schema 不是对象');
    }
    schemas[name] = decoded;
  }

  return CafeSession.mockBundle(
    prompts: prompts,
    schemas: SchemaCatalog.fromMaps(schemas),
    opening: await _example('valid_cafe_opening.json'),
    remembered: await _example('valid_cafe_order_remembered.json'),
  );
}

Future<Map<String, dynamic>> _example(String name) async {
  final text = await rootBundle.loadString('assets/examples/turn_output/$name');
  final decoded = jsonDecode(text);
  if (decoded is! Map<String, dynamic>) {
    throw FormatException('$name 不是对象');
  }
  return decoded;
}
