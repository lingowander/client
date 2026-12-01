// SPDX-License-Identifier: GPL-3.0-only

import '../render.dart';
import 'session_log.dart';

/// Rebuilds the player-visible transcript from a session log.
///
/// This does not construct a provider.
String replayTranscript(String jsonl) {
  return transcriptFromRecords(parseJsonl(jsonl));
}

String transcriptFromRecords(List<Map<String, dynamic>> records) {
  final buffer = StringBuffer();
  var resolved = false;
  for (final record in records) {
    if (record['record'] != 'turn') continue;
    final player = record['player_input'];
    final index = record['turn_index'];
    if (player is String && (player.isNotEmpty || index != 0)) {
      buffer
        ..writeln('You: $player')
        ..writeln();
    }
    final output = record['turn_output'];
    if (output is Map) {
      final map = output.cast<String, dynamic>();
      buffer
        ..writeln(renderNpc(map))
        ..writeln();
      resolved = isResolved(map);
    }
  }
  if (resolved) {
    buffer.writeln('这一场到这里。');
  }
  return buffer.toString();
}
