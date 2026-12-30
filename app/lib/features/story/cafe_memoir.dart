// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_core/lingo_core.dart';

/// Default original language for the mock cafe opening (`zh→en` target).
const kCafeDefaultOriginalLang = CafeSession.pairTgt;

/// Language of text that was actually shown.
///
/// Prefer the payload `lang` for that line. If it is missing, use the script
/// of the displayed string. A tag-only change that does not alter the shown
/// text is not treated as the original language.
String cafeDisplayedOriginalLang(
  String text, {
  String? declaredLang,
  String? fallbackLang,
}) {
  final declared = declaredLang?.trim();
  if (declared != null && declared.isNotEmpty) return declared;
  if (_containsHan(text)) return CafeSession.pairSrc;
  if (text.trim().isNotEmpty) return kCafeDefaultOriginalLang;
  final fallback = fallbackLang?.trim();
  if (fallback != null && fallback.isNotEmpty) return fallback;
  return kCafeDefaultOriginalLang;
}

bool _containsHan(String text) {
  for (final rune in text.runes) {
    if (rune >= 0x4E00 && rune <= 0x9FFF) return true;
  }
  return false;
}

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

/// One displayed line and the language of that shown text.
class MemoirShownLine {
  const MemoirShownLine({required this.text, required this.lang});

  final String text;
  final String lang;
}

/// In-memory current language. Tests may inject this object. Memoir
/// [originalLang] follows the displayed text, not a tag-only mutation.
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
    String? playerLang,
    List<MemoirShownLine>? lines,
  }) {
    if (playerInput.isNotEmpty) {
      _append(
        momentId: momentId,
        originalLang: playerLang ?? originalLang,
        originalText: playerInput,
        speaker: MemoirSpeaker.player,
      );
    }
    if (lines != null) {
      for (final line in lines) {
        if (line.text.isEmpty) continue;
        _append(
          momentId: momentId,
          originalLang: line.lang,
          originalText: line.text,
          speaker: MemoirSpeaker.mika,
        );
      }
      return;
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
