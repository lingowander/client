// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_core/lingo_core.dart';

/// Default original language for the mock cafe opening (`zh→en` target).
const kCafeDefaultOriginalLang = CafeSession.pairTgt;

/// Who spoke a memoir line. Display prefixes match the dialogue panel.
enum MemoirSpeaker { player, mika }

/// One frozen memoir line. [originalLang] and [originalText] are copied at
/// write time and are not rewritten when the current language later changes.
class MemoirEntry {
  const MemoirEntry({
    required this.entryId,
    required this.momentId,
    required this.originalLang,
    required this.originalText,
    required this.speaker,
  });

  final String entryId;
  final String momentId;
  final String originalLang;
  final String originalText;
  final MemoirSpeaker speaker;

  /// Same wording the dialogue panel showed for this line.
  String get displayText {
    switch (speaker) {
      case MemoirSpeaker.player:
        return '你：$originalText';
      case MemoirSpeaker.mika:
        return 'Mika：$originalText';
    }
  }
}

/// In-memory current language. Tests mutate [code] to stand in for a later
/// language switch. This is not the F05 settings screen.
class CafeCurrentLanguage {
  CafeCurrentLanguage([this.code = kCafeDefaultOriginalLang]);

  String code;
}

/// Session memoir. Entries are appended when a beat is shown. Existing
/// entries are never rewritten. This log is not persisted.
class CafeMemoirLog {
  final List<MemoirEntry> _entries = [];

  List<MemoirEntry> get entries => List<MemoirEntry>.unmodifiable(_entries);

  void clear() => _entries.clear();

  /// Records the player line (when present) and each Mika line, in the order
  /// the dialogue panel shows them. Language and text are snapshotted now.
  void recordBeat({
    required String momentId,
    required String originalLang,
    required String playerInput,
    required List<String> lineTexts,
  }) {
    if (playerInput.isNotEmpty) {
      _append(
        momentId: momentId,
        originalLang: originalLang,
        originalText: playerInput,
        speaker: MemoirSpeaker.player,
      );
    }
    for (final text in lineTexts) {
      if (text.isEmpty) continue;
      _append(
        momentId: momentId,
        originalLang: originalLang,
        originalText: text,
        speaker: MemoirSpeaker.mika,
      );
    }
  }

  void _append({
    required String momentId,
    required String originalLang,
    required String originalText,
    required MemoirSpeaker speaker,
  }) {
    _entries.add(
      MemoirEntry(
        entryId: 'm${_entries.length}',
        momentId: momentId,
        originalLang: originalLang,
        originalText: originalText,
        speaker: speaker,
      ),
    );
  }
}
