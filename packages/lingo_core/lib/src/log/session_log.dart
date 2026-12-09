// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

/// One JSON object per line. The writer does not add timestamps, so two mock
/// runs with the same seed and inputs produce the same bytes.
class SessionLog {
  SessionLog(this.file);

  /// Keeps the same bytes as a file log, without a path the phone can write.
  SessionLog.memory() : file = null;

  final File? file;
  final StringBuffer _memory = StringBuffer();
  IOSink? _sink;
  var _open = false;

  /// Lines written so far. A file log mirrors them here, so this matches the
  /// file after [close].
  String get text => _memory.toString();

  void open() {
    if (_open) return;
    _open = true;
    final target = file;
    if (target == null) return;
    target.parent.createSync(recursive: true);
    _sink = target.openWrite();
  }

  void write(Map<String, dynamic> record) {
    if (!_open) {
      throw StateError('session log is not open');
    }
    final line = jsonEncode(record);
    _memory.writeln(line);
    _sink?.writeln(line);
  }

  Future<void> close() async {
    final sink = _sink;
    if (sink == null) return;
    _sink = null;
    await sink.flush();
    await sink.close();
  }
}

List<Map<String, dynamic>> parseJsonl(String text) {
  final records = <Map<String, dynamic>>[];
  for (final line in const LineSplitter().convert(text)) {
    if (line.isEmpty) continue;
    final decoded = jsonDecode(line);
    if (decoded is! Map) {
      throw FormatException('log line is not a JSON object');
    }
    records.add(decoded.cast<String, dynamic>());
  }
  return records;
}
