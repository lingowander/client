// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

/// Walks upward until the published turn_output schema is found.
Directory findRepoRoot() {
  final starts = <Directory>[Directory.current];
  try {
    final scriptPath = Platform.script.toFilePath();
    if (scriptPath.isNotEmpty) {
      starts.add(File(scriptPath).parent);
    }
  } on Object {
    // `dart test` may expose a non-file script URI.
  }
  for (final start in starts) {
    var dir = start.absolute;
    while (true) {
      final marker = File(
        joinPath(dir.path, const [
          'packages',
          'lingo_protocol',
          'schema',
          'turn_output.schema.json',
        ]),
      );
      if (marker.existsSync()) return dir;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
  }
  throw StateError('找不到客户端仓库根目录（packages/lingo_protocol/schema）。请在仓库内运行。');
}

String joinPath(String root, List<String> parts) {
  var path = root;
  for (final part in parts) {
    if (path.endsWith(Platform.pathSeparator)) {
      path = '$path$part';
    } else {
      path = '$path${Platform.pathSeparator}$part';
    }
  }
  return path;
}
