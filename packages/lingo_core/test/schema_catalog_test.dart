// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:test/test.dart';

void main() {
  late Directory root;
  late SchemaCatalog catalog;

  setUpAll(() {
    root = findRepoRoot();
    catalog = SchemaCatalog.fromDirectory(
      Directory(
        joinPath(root.path, const ['packages', 'lingo_protocol', 'schema']),
      ),
    );
  });

  test('task_type wires match the enum stored in common', () {
    final common = jsonDecode(
      File(
        joinPath(root.path, const [
          'packages',
          'lingo_protocol',
          'schema',
          'common.schema.json',
        ]),
      ).readAsStringSync(),
    );
    final found = _enumContaining(common, const {'turn', 'turn_analysis'});
    expect(found, isNotNull);
    expect(found!.toSet(), TaskType.wires);
  });

  test('protocol examples pass or fail with the published files', () {
    for (final contract in const ['turn_output', 'turn_analysis']) {
      final directory = Directory(
        joinPath(root.path, [
          'packages',
          'lingo_protocol',
          'examples',
          contract,
        ]),
      );
      final files = directory.listSync().whereType<File>().toList();
      expect(files, isNotEmpty);
      for (final file in files) {
        final instance = jsonDecode(file.readAsStringSync());
        final errors = catalog.validate(contract, instance);
        final name = file.uri.pathSegments.last;
        if (name.startsWith('valid_')) {
          expect(errors, isEmpty, reason: '$name $errors');
        } else if (name.startsWith('invalid_')) {
          expect(errors, isNotEmpty, reason: name);
        }
      }
    }
  });

  test('a non-uuid turn_id is rejected', () {
    final example = jsonDecode(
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
    example['turn_id'] = 'not-a-uuid';
    expect(catalog.validate('turn_output', example), isNotEmpty);
  });

  test('validation follows refs after definition names change', () {
    final directory = Directory(
      joinPath(root.path, const ['packages', 'lingo_protocol', 'schema']),
    );
    final byName = <String, Map<String, dynamic>>{};
    for (final entity in directory.listSync()) {
      if (entity is! File || !entity.path.endsWith('.schema.json')) continue;
      final name = entity.uri.pathSegments.last.replaceFirst(
        '.schema.json',
        '',
      );
      final decoded = jsonDecode(entity.readAsStringSync());
      byName[name] = (decoded as Map).cast<String, dynamic>();
    }
    final rename = <String, String>{};
    var next = 0;
    for (final schema in byName.values) {
      final defs = schema[r'$defs'];
      if (defs is! Map) continue;
      for (final key in defs.keys) {
        final name = key.toString();
        expect(rename.containsKey(name), isFalse, reason: 'duplicate $name');
        rename[name] = 'alias$next';
        next += 1;
      }
    }
    expect(rename, isNotEmpty);
    final rewritten = <String, Map<String, dynamic>>{};
    for (final entry in byName.entries) {
      rewritten[entry.key] = (_rewrite(entry.value, rename) as Map)
          .cast<String, dynamic>();
    }
    final renamed = SchemaCatalog.fromMaps(rewritten);
    final opening = jsonDecode(
      File(
        joinPath(root.path, const [
          'packages',
          'lingo_protocol',
          'examples',
          'turn_output',
          'valid_cafe_opening.json',
        ]),
      ).readAsStringSync(),
    );
    final invalid = jsonDecode(
      File(
        joinPath(root.path, const [
          'packages',
          'lingo_protocol',
          'examples',
          'turn_output',
          'invalid_schema_name.json',
        ]),
      ).readAsStringSync(),
    );
    expect(renamed.validate('turn_output', opening), isEmpty);
    expect(renamed.validate('turn_output', invalid), isNotEmpty);
  });

  test('an unknown keyword is rejected instead of ignored', () {
    expect(
      () => SchemaCatalog.fromMaps({
        'sample': {r'$id': 'urn:test:sample', 'oneOf': <Object?>[]},
      }),
      throwsA(isA<UnsupportedSchemaKeyword>()),
    );
  });
}

Set<String>? _enumContaining(Object? node, Set<String> required) {
  if (node is Map) {
    final values = node['enum'];
    if (values is List) {
      final asStrings = values.whereType<String>().toSet();
      if (required.every(asStrings.contains)) return asStrings;
    }
    for (final value in node.values) {
      final found = _enumContaining(value, required);
      if (found != null) return found;
    }
  } else if (node is List) {
    for (final value in node) {
      final found = _enumContaining(value, required);
      if (found != null) return found;
    }
  }
  return null;
}

Object? _rewrite(Object? node, Map<String, String> rename) {
  if (node is List) {
    return [for (final item in node) _rewrite(item, rename)];
  }
  if (node is Map) {
    final out = <String, dynamic>{};
    node.forEach((key, value) {
      final name = key.toString();
      if (name == r'$defs' && value is Map) {
        final defs = <String, dynamic>{};
        value.forEach((defKey, defValue) {
          final original = defKey.toString();
          defs[rename[original] ?? original] = _rewrite(defValue, rename);
        });
        out[name] = defs;
      } else if (name == r'$ref' && value is String) {
        out[name] = _rewriteRef(value, rename);
      } else {
        out[name] = _rewrite(value, rename);
      }
    });
    return out;
  }
  return node;
}

String _rewriteRef(String ref, Map<String, String> rename) {
  final hash = ref.indexOf('#');
  if (hash == -1) return ref;
  final parts = ref.substring(hash + 1).split('/');
  for (var i = 0; i < parts.length - 1; i++) {
    if (parts[i] == r'$defs') {
      final renamed = rename[parts[i + 1]];
      if (renamed != null) parts[i + 1] = renamed;
    }
  }
  return '${ref.substring(0, hash)}#${parts.join('/')}';
}
