// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'json_schema_validator.dart';

/// Loads the lingo_protocol schema documents and validates one instance
/// against a contract file (`turn_output`, `turn_analysis`, …).
///
/// The contract is the schema file name. `$defs` names are followed only
/// through `$ref`.
class SchemaCatalog {
  SchemaCatalog._(this._validator, this._byName);

  final JsonSchemaValidator _validator;
  final Map<String, _SchemaDocument> _byName;

  factory SchemaCatalog.fromDirectory(Directory directory) {
    final byName = <String, Map<String, dynamic>>{};
    for (final entity in directory.listSync()) {
      if (entity is! File || !entity.path.endsWith('.schema.json')) continue;
      final name = _contractName(entity);
      final decoded = jsonDecode(entity.readAsStringSync());
      if (decoded is! Map<String, dynamic>) {
        throw FormatException('${entity.path} is not a JSON object');
      }
      byName[name] = decoded;
    }
    return SchemaCatalog.fromMaps(byName);
  }

  factory SchemaCatalog.fromMaps(Map<String, Map<String, dynamic>> byName) {
    final byId = <String, Map<String, dynamic>>{};
    final documents = <String, _SchemaDocument>{};
    for (final entry in byName.entries) {
      final id = entry.value[r'$id'];
      if (id is! String || id.isEmpty) {
        throw FormatException('${entry.key} schema is missing \$id');
      }
      byId[id] = entry.value;
      documents[entry.key] = _SchemaDocument(id, entry.value);
    }
    final validator = JsonSchemaValidator(byId);
    for (final schema in byId.values) {
      validator.assertSupported(schema);
    }
    return SchemaCatalog._(validator, documents);
  }

  List<String> validate(String contract, Object? instance) {
    final document = _byName[contract];
    if (document == null) {
      throw ArgumentError.value(contract, 'contract', 'unknown schema');
    }
    return _validator.evaluate(document.id, document.schema, instance);
  }
}

class _SchemaDocument {
  const _SchemaDocument(this.id, this.schema);

  final String id;
  final Map<String, dynamic> schema;
}

String _contractName(File file) {
  final name = file.uri.pathSegments.last;
  const suffix = '.schema.json';
  if (!name.endsWith(suffix)) {
    throw FormatException('unexpected schema file: $name');
  }
  return name.substring(0, name.length - suffix.length);
}
