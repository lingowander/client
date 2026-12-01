// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import '../task_type.dart';

/// A versioned prompt template. [promptId] and [promptVersion] are the values
/// a turn output must copy into `meta` as two separate fields.
class PromptTemplate {
  const PromptTemplate({
    required this.promptId,
    required this.promptVersion,
    required this.taskType,
    required this.body,
    required this.path,
  });

  final String promptId;
  final String promptVersion;
  final TaskType taskType;
  final String body;
  final String path;
}

class PromptManifest {
  PromptManifest(this.prompts);

  final List<PromptTemplate> prompts;

  static PromptManifest load(Directory directory) {
    final manifestFile = File(_child(directory.path, 'manifest.json'));
    final decoded = jsonDecode(manifestFile.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      throw FormatException('prompt manifest is not an object');
    }
    final entries = decoded['prompts'];
    if (entries is! List) {
      throw FormatException('prompt manifest is missing prompts');
    }
    final prompts = <PromptTemplate>[];
    for (final entry in entries) {
      if (entry is! Map) {
        throw FormatException('prompt manifest entry is not an object');
      }
      final promptId = entry['prompt_id'];
      final promptVersion = entry['prompt_version'];
      final taskType = entry['task_type'];
      final relativePath = entry['path'];
      if (promptId is! String ||
          promptVersion is! String ||
          taskType is! String ||
          relativePath is! String) {
        throw FormatException('prompt manifest entry is incomplete');
      }
      final file = File(_child(directory.path, relativePath));
      final parsed = _parseTemplate(file.readAsStringSync(), file.path);
      if (parsed.promptId != promptId ||
          parsed.promptVersion != promptVersion ||
          parsed.taskType.wire != taskType) {
        throw FormatException(
          '${file.path} header does not match the manifest '
          '($promptId $promptVersion $taskType)',
        );
      }
      prompts.add(parsed);
    }
    return PromptManifest(prompts);
  }

  PromptTemplate require(String promptId, String promptVersion) {
    for (final prompt in prompts) {
      if (prompt.promptId == promptId &&
          prompt.promptVersion == promptVersion) {
        return prompt;
      }
    }
    throw StateError('prompt $promptId@$promptVersion is not in the manifest');
  }
}

PromptTemplate _parseTemplate(String source, String path) {
  final lines = source.split('\n');
  if (lines.isEmpty || lines.first.trim() != '---') {
    throw FormatException('$path is missing a prompt header');
  }
  final header = <String, String>{};
  var index = 1;
  for (; index < lines.length; index++) {
    final line = lines[index].trim();
    if (line == '---') {
      index += 1;
      break;
    }
    final colon = line.indexOf(':');
    if (colon <= 0) {
      throw FormatException('$path has a bad header line: $line');
    }
    header[line.substring(0, colon).trim()] = line.substring(colon + 1).trim();
  }
  final promptId = header['prompt_id'];
  final promptVersion = header['prompt_version'];
  final taskType = header['task_type'];
  if (promptId == null || promptVersion == null || taskType == null) {
    throw FormatException(
      '$path header needs prompt_id, prompt_version, task_type',
    );
  }
  final body = lines.sublist(index).join('\n').trim();
  return PromptTemplate(
    promptId: promptId,
    promptVersion: promptVersion,
    taskType: TaskType.parse(taskType),
    body: body,
    path: path,
  );
}

String _child(String root, String relative) {
  final separator = Platform.pathSeparator;
  final normalized = relative.replaceAll('/', separator);
  if (root.endsWith(separator)) return '$root$normalized';
  return '$root$separator$normalized';
}
