// SPDX-License-Identifier: GPL-3.0-only

/// Player-visible text. Learning fields stay off the screen. Optional
/// `translation` stays in the JSON and is not printed.
String renderNpc(Map<String, dynamic> output) {
  final speaker = output['speaker'];
  final name = speaker == 'npc_mika' ? 'Mika' : '$speaker';
  final buffer = StringBuffer();
  final lines = output['lines'];
  if (lines is List) {
    for (final line in lines) {
      if (line is! Map) continue;
      buffer.writeln('$name [${line['expression']}]: ${line['text']}');
    }
  }
  final choices = output['choices'];
  if (choices is List && choices.isNotEmpty) {
    buffer.writeln();
    for (var i = 0; i < choices.length; i++) {
      final choice = choices[i];
      if (choice is! Map) continue;
      buffer.writeln('${i + 1}. ${choice['text']}');
    }
  }
  return buffer.toString().trimRight();
}

bool isResolved(Map<String, dynamic> output) {
  final state = output['scene_state'];
  return state is Map && state['goal_progress'] == 'resolved';
}

/// Maps a typed menu number to that choice's text. The logged player input
/// is the text that entered the turn, so a rerun does not interpret twice.
String interpretPlayerInput(String raw, Map<String, dynamic>? previous) {
  final trimmed = raw.trim();
  if (previous == null) return trimmed;
  final index = int.tryParse(trimmed);
  final choices = previous['choices'];
  if (index == null || choices is! List) return trimmed;
  if (index < 1 || index > choices.length) return trimmed;
  final choice = choices[index - 1];
  if (choice is Map && choice['text'] is String) {
    return choice['text'] as String;
  }
  return trimmed;
}
