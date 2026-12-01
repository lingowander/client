// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';

/// A draft 2020-12 subset used to check model output against the schema
/// documents in lingo_protocol.
///
/// References are resolved by `$id` and JSON Pointer. Definition names are
/// not part of the caller's contract.
///
/// `format: uuid` is asserted. Draft 2020-12 leaves `format` as an annotation
/// unless a format checker is enabled; the protocol's Python validator
/// enables one, and turn ids are UUID strings.
///
/// An unrecognized schema keyword throws [UnsupportedSchemaKeyword]. Keys
/// inside `properties` and `$defs` are instance fields and definition names,
/// not keywords.
class JsonSchemaValidator {
  JsonSchemaValidator(this._documentsById);

  final Map<String, Map<String, dynamic>> _documentsById;

  static const _knownKeywords = <String>{
    r'$ref',
    r'$id',
    r'$schema',
    r'$defs',
    r'$comment',
    r'$anchor',
    'title',
    'description',
    'examples',
    'default',
    'deprecated',
    'type',
    'enum',
    'const',
    'properties',
    'required',
    'additionalProperties',
    'items',
    'minItems',
    'maxItems',
    'minLength',
    'maxLength',
    'pattern',
    'format',
    'minimum',
    'maximum',
    'exclusiveMinimum',
    'exclusiveMaximum',
    'minProperties',
    'maxProperties',
  };

  /// Values are schemas, but the keys are not keywords.
  static const _schemaMapKeywords = <String>{'properties', r'$defs'};

  /// Values are annotations or instance constraints, not nested schemas.
  static const _nonSchemaKeywords = <String>{
    r'$ref',
    r'$id',
    r'$schema',
    r'$comment',
    r'$anchor',
    'title',
    'description',
    'examples',
    'default',
    'deprecated',
    'enum',
    'const',
    'required',
    'type',
    'format',
    'pattern',
    'minLength',
    'maxLength',
    'minimum',
    'maximum',
    'exclusiveMinimum',
    'exclusiveMaximum',
    'minItems',
    'maxItems',
    'minProperties',
    'maxProperties',
  };

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final _patterns = <String, RegExp>{};

  void assertSupported(Object? node) {
    if (node is List) {
      for (final value in node) {
        assertSupported(value);
      }
      return;
    }
    if (node is! Map) return;
    for (final key in node.keys) {
      final name = key.toString();
      if (!_knownKeywords.contains(name)) {
        throw UnsupportedSchemaKeyword(name);
      }
    }
    for (final entry in node.entries) {
      final name = entry.key.toString();
      final value = entry.value;
      if (_schemaMapKeywords.contains(name)) {
        if (value is Map) {
          for (final child in value.values) {
            assertSupported(child);
          }
        }
        continue;
      }
      if (_nonSchemaKeywords.contains(name)) continue;
      assertSupported(value);
    }
  }

  List<String> evaluate(String documentId, Object? schema, Object? instance) {
    return _eval(documentId, schema, instance, '', 0);
  }

  List<String> _eval(
    String documentId,
    Object? schema,
    Object? instance,
    String path,
    int depth,
  ) {
    if (depth > 80) {
      throw StateError('schema evaluation nested too deeply');
    }
    if (schema == true) return const [];
    if (schema == false) {
      return ['${_at(path)}: rejected by boolean schema false'];
    }
    if (schema is! Map) {
      throw UnsupportedSchemaKeyword('schema node is ${schema.runtimeType}');
    }
    final errors = <String>[];
    final ref = schema[r'$ref'];
    if (ref is String) {
      final target = _resolve(ref, documentId);
      errors.addAll(
        _eval(target.documentId, target.schema, instance, path, depth + 1),
      );
    }
    errors.addAll(_apply(documentId, schema, instance, path, depth));
    if (errors.length > 40) {
      return [...errors.take(40), '${_at(path)}: further errors omitted'];
    }
    return errors;
  }

  List<String> _apply(
    String documentId,
    Map<dynamic, dynamic> schema,
    Object? instance,
    String path,
    int depth,
  ) {
    final errors = <String>[];
    final typeValue = schema['type'];
    if (typeValue is String) {
      if (!_matchesType(typeValue, instance)) {
        errors.add('${_at(path)}: expected type $typeValue');
      }
    } else if (typeValue is List) {
      final ok = typeValue.any(
        (type) => type is String && _matchesType(type, instance),
      );
      if (!ok) {
        errors.add('${_at(path)}: expected one of $typeValue');
      }
    }

    if (schema.containsKey('const') && !_jsonEqual(schema['const'], instance)) {
      errors.add('${_at(path)}: expected ${jsonEncode(schema['const'])}');
    }
    final enumValues = schema['enum'];
    if (enumValues is List &&
        !enumValues.any((value) => _jsonEqual(value, instance))) {
      errors.add(
        '${_at(path)}: ${jsonEncode(instance)} is not an allowed value',
      );
    }

    if (instance is String) {
      final minLength = schema['minLength'];
      if (minLength is int && instance.runes.length < minLength) {
        errors.add('${_at(path)}: shorter than $minLength');
      }
      final maxLength = schema['maxLength'];
      if (maxLength is int && instance.runes.length > maxLength) {
        errors.add('${_at(path)}: longer than $maxLength');
      }
      final pattern = schema['pattern'];
      if (pattern is String && !_regex(pattern).hasMatch(instance)) {
        errors.add('${_at(path)}: does not match $pattern');
      }
      final format = schema['format'];
      if (format is String) {
        if (format != 'uuid') {
          throw UnsupportedSchemaKeyword('format $format');
        }
        if (!_uuid.hasMatch(instance)) {
          errors.add('${_at(path)}: is not a UUID');
        }
      }
    }

    if (instance is num) {
      final minimum = schema['minimum'];
      if (minimum is num && instance < minimum) {
        errors.add('${_at(path)}: below minimum $minimum');
      }
      final maximum = schema['maximum'];
      if (maximum is num && instance > maximum) {
        errors.add('${_at(path)}: above maximum $maximum');
      }
      final exclusiveMinimum = schema['exclusiveMinimum'];
      if (exclusiveMinimum is num && instance <= exclusiveMinimum) {
        errors.add('${_at(path)}: not above $exclusiveMinimum');
      }
      final exclusiveMaximum = schema['exclusiveMaximum'];
      if (exclusiveMaximum is num && instance >= exclusiveMaximum) {
        errors.add('${_at(path)}: not below $exclusiveMaximum');
      }
    }

    if (instance is List) {
      final minItems = schema['minItems'];
      if (minItems is int && instance.length < minItems) {
        errors.add('${_at(path)}: fewer than $minItems items');
      }
      final maxItems = schema['maxItems'];
      if (maxItems is int && instance.length > maxItems) {
        errors.add('${_at(path)}: more than $maxItems items');
      }
      final items = schema['items'];
      if (items != null) {
        if (items is List) {
          throw UnsupportedSchemaKeyword('items as an array');
        }
        for (var i = 0; i < instance.length; i++) {
          errors.addAll(
            _eval(documentId, items, instance[i], '$path/$i', depth + 1),
          );
        }
      }
    }

    if (instance is Map) {
      final required = schema['required'];
      if (required is List) {
        for (final key in required) {
          if (key is String && !instance.containsKey(key)) {
            errors.add('${_at(path)}: missing $key');
          }
        }
      }
      final properties = schema['properties'];
      final known = <String>{};
      if (properties is Map) {
        for (final entry in properties.entries) {
          final key = entry.key.toString();
          known.add(key);
          if (!instance.containsKey(key)) continue;
          errors.addAll(
            _eval(
              documentId,
              entry.value,
              instance[key],
              _child(path, key),
              depth + 1,
            ),
          );
        }
      }
      final minProperties = schema['minProperties'];
      if (minProperties is int && instance.length < minProperties) {
        errors.add('${_at(path)}: fewer than $minProperties properties');
      }
      final maxProperties = schema['maxProperties'];
      if (maxProperties is int && instance.length > maxProperties) {
        errors.add('${_at(path)}: more than $maxProperties properties');
      }
      if (schema.containsKey('additionalProperties')) {
        final additional = schema['additionalProperties'];
        for (final key in instance.keys) {
          final name = key.toString();
          if (known.contains(name)) continue;
          if (additional == false) {
            errors.add('${_at(path)}: unexpected property $name');
          } else if (additional is Map) {
            errors.addAll(
              _eval(
                documentId,
                additional,
                instance[key],
                _child(path, name),
                depth + 1,
              ),
            );
          } else if (additional != true) {
            throw UnsupportedSchemaKeyword('additionalProperties');
          }
        }
      }
    }
    return errors;
  }

  _Resolved _resolve(String ref, String currentId) {
    final hash = ref.indexOf('#');
    final uri = hash == -1 ? ref : ref.substring(0, hash);
    final fragment = hash == -1 ? '' : ref.substring(hash + 1);
    final documentId = uri.isEmpty ? currentId : uri;
    final document = _documentsById[documentId];
    if (document == null) {
      throw StateError('unresolved schema \$id: $documentId');
    }
    if (fragment.isEmpty) {
      return _Resolved(documentId, document);
    }
    return _Resolved(documentId, _pointer(document, fragment));
  }

  Object? _pointer(Object? node, String fragment) {
    if (!fragment.startsWith('/')) {
      throw FormatException('JSON pointer must start with /: $fragment');
    }
    var current = node;
    for (final raw in fragment.split('/').skip(1)) {
      final key = _unescape(Uri.decodeComponent(raw));
      if (current is List) {
        final index = int.tryParse(key);
        if (index == null || index < 0 || index >= current.length) {
          throw FormatException('bad JSON pointer index $key');
        }
        current = current[index];
      } else if (current is Map) {
        if (!current.containsKey(key)) {
          throw FormatException('JSON pointer segment not found: $key');
        }
        current = current[key];
      } else {
        throw FormatException('cannot walk JSON pointer through $current');
      }
    }
    return current;
  }

  String _unescape(String segment) {
    final buffer = StringBuffer();
    for (var i = 0; i < segment.length; i++) {
      if (segment[i] == '~' && i + 1 < segment.length) {
        final next = segment[i + 1];
        if (next == '1') {
          buffer.write('/');
          i += 1;
          continue;
        }
        if (next == '0') {
          buffer.write('~');
          i += 1;
          continue;
        }
      }
      buffer.write(segment[i]);
    }
    return buffer.toString();
  }

  bool _matchesType(String type, Object? instance) {
    switch (type) {
      case 'object':
        return instance is Map;
      case 'array':
        return instance is List;
      case 'string':
        return instance is String;
      case 'boolean':
        return instance is bool;
      case 'integer':
        return instance is int;
      case 'number':
        return instance is num;
      case 'null':
        return instance == null;
      default:
        throw UnsupportedSchemaKeyword('type $type');
    }
  }

  RegExp _regex(String pattern) =>
      _patterns.putIfAbsent(pattern, () => RegExp(pattern));

  bool _jsonEqual(Object? a, Object? b) {
    if (a is num && b is num) return a == b;
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_jsonEqual(a[i], b[i])) return false;
      }
      return true;
    }
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key) || !_jsonEqual(a[key], b[key])) return false;
      }
      return true;
    }
    return a == b;
  }

  String _child(String path, String key) {
    final escaped = key.replaceAll('~', '~0').replaceAll('/', '~1');
    return '$path/$escaped';
  }

  String _at(String path) => path.isEmpty ? '/' : path;
}

class _Resolved {
  const _Resolved(this.documentId, this.schema);

  final String documentId;
  final Object? schema;
}

class UnsupportedSchemaKeyword implements Exception {
  UnsupportedSchemaKeyword(this.keyword);

  final String keyword;

  @override
  String toString() => 'unsupported JSON Schema keyword: $keyword';
}
