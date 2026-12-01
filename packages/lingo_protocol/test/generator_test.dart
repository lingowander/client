// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('generated Dart matches the schema', () {
    final root = _packageRoot();
    final result = Process.runSync('python3', [
      'tool/generate_types.py',
      '--check',
    ], workingDirectory: root.path);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });

  test('generator keeps integer defs and distinct list patterns', () {
    final root = _packageRoot();
    final result = Process.runSync('python3', [
      'tool/test_generate_types.py',
    ], workingDirectory: root.path);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  });
}

Directory _packageRoot() {
  var dir = Directory.current;
  while (true) {
    if (File('${dir.path}/tool/generate_types.py').existsSync()) {
      return dir;
    }
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('lingo_protocol package root not found');
    }
    dir = parent;
  }
}
