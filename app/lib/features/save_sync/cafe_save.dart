// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:path_provider/path_provider.dart';

/// Current on-disk format. Unknown versions are treated as no save.
const cafeSaveVersion = 1;

/// File name inside the app support directory.
const cafeSaveFileName = 'cafe_opening_v1.json';

/// One displayed beat: the player line that produced it, and Mika's lines.
class CafeSaveBeat {
  const CafeSaveBeat({
    required this.playerInput,
    required this.lines,
    required this.resolved,
  });

  final String playerInput;
  final List<CafeSaveLine> lines;
  final bool resolved;

  Map<String, dynamic> toJson() => {
    'player_input': playerInput,
    'resolved': resolved,
    'lines': [for (final line in lines) line.toJson()],
  };

  static CafeSaveBeat? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final playerInput = raw['player_input'];
    final resolved = raw['resolved'];
    final linesRaw = raw['lines'];
    if (playerInput is! String || resolved is! bool || linesRaw is! List) {
      return null;
    }
    final lines = <CafeSaveLine>[];
    for (final item in linesRaw) {
      final line = CafeSaveLine.tryParse(item);
      if (line == null) return null;
      lines.add(line);
    }
    return CafeSaveBeat(
      playerInput: playerInput,
      lines: lines,
      resolved: resolved,
    );
  }

  factory CafeSaveBeat.fromTurn(PlayedTurn turn) {
    return CafeSaveBeat(
      playerInput: turn.playerInput,
      lines: cafeSaveLinesFromOutput(turn.output),
      resolved: turn.resolved,
    );
  }
}

class CafeSaveLine {
  const CafeSaveLine({required this.expression, required this.text});

  final String expression;
  final String text;

  Map<String, dynamic> toJson() => {'expression': expression, 'text': text};

  static CafeSaveLine? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final expression = raw['expression'];
    final text = raw['text'];
    if (expression is! String || text is! String || text.isEmpty) return null;
    return CafeSaveLine(expression: expression, text: text);
  }
}

/// Local progress for the mock cafe opening. [version] is the format field.
class CafeOpeningSave {
  const CafeOpeningSave({
    required this.version,
    required this.sceneId,
    required this.seed,
    required this.beatIndex,
    required this.resolved,
    required this.playerInputs,
    required this.beats,
  });

  final int version;
  final String sceneId;
  final int seed;
  final int beatIndex;
  final bool resolved;
  final List<String> playerInputs;
  final List<CafeSaveBeat> beats;

  Map<String, dynamic> toJson() => {
    'version': version,
    'scene_id': sceneId,
    'seed': seed,
    'beat_index': beatIndex,
    'resolved': resolved,
    'player_inputs': playerInputs,
    'beats': [for (final beat in beats) beat.toJson()],
  };

  factory CafeOpeningSave.fromHistory(List<PlayedTurn> history) {
    if (history.isEmpty) {
      throw ArgumentError('history is empty');
    }
    return CafeOpeningSave(
      version: cafeSaveVersion,
      sceneId: CafeSession.sceneId,
      seed: CafeSession.defaultSeed,
      beatIndex: history.length - 1,
      resolved: history.last.resolved,
      playerInputs: [for (final turn in history.skip(1)) turn.playerInput],
      beats: [for (final turn in history) CafeSaveBeat.fromTurn(turn)],
    );
  }
}

List<CafeSaveLine> cafeSaveLinesFromOutput(Map<String, dynamic> output) {
  final raw = output['lines'];
  if (raw is! List) return const [];
  final lines = <CafeSaveLine>[];
  for (final line in raw) {
    if (line is! Map) continue;
    final text = line['text'];
    if (text is! String || text.isEmpty) continue;
    final expression = line['expression'];
    lines.add(
      CafeSaveLine(
        expression: expression is String ? expression : 'neutral',
        text: text,
      ),
    );
  }
  return lines;
}

/// Parses a save blob. Corrupt or unknown formats return null.
CafeOpeningSave? parseCafeOpeningSave(String text) {
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map) return null;
    final version = decoded['version'];
    final sceneId = decoded['scene_id'];
    final seed = decoded['seed'];
    final beatIndex = decoded['beat_index'];
    final resolved = decoded['resolved'];
    final inputsRaw = decoded['player_inputs'];
    final beatsRaw = decoded['beats'];
    if (version is! int || version != cafeSaveVersion) return null;
    if (sceneId is! String || sceneId != CafeSession.sceneId) return null;
    if (seed is! int || seed != CafeSession.defaultSeed) return null;
    if (beatIndex is! int || beatIndex < 0) return null;
    if (resolved is! bool) return null;
    if (inputsRaw is! List || beatsRaw is! List) return null;
    final playerInputs = <String>[];
    for (final item in inputsRaw) {
      if (item is! String || item.isEmpty) return null;
      playerInputs.add(item);
    }
    final beats = <CafeSaveBeat>[];
    for (final item in beatsRaw) {
      final beat = CafeSaveBeat.tryParse(item);
      if (beat == null) return null;
      beats.add(beat);
    }
    if (beats.isEmpty) return null;
    if (beats.length != playerInputs.length + 1) return null;
    if (beatIndex != beats.length - 1) return null;
    if (beats.first.playerInput.isNotEmpty) return null;
    for (var i = 0; i < playerInputs.length; i++) {
      if (beats[i + 1].playerInput != playerInputs[i]) return null;
    }
    if (beats.last.resolved != resolved) return null;
    for (var i = 0; i < beats.length - 1; i++) {
      if (beats[i].resolved) return null;
    }
    return CafeOpeningSave(
      version: version,
      sceneId: sceneId,
      seed: seed,
      beatIndex: beatIndex,
      resolved: resolved,
      playerInputs: playerInputs,
      beats: beats,
    );
  } catch (_) {
    return null;
  }
}

bool cafeSaveMatchesHistory(CafeOpeningSave save, List<PlayedTurn> history) {
  if (history.length != save.beats.length) return false;
  if (history.last.resolved != save.resolved) return false;
  for (var i = 0; i < history.length; i++) {
    final turn = history[i];
    final beat = save.beats[i];
    if (turn.playerInput != beat.playerInput) return false;
    if (turn.resolved != beat.resolved) return false;
    final lines = cafeSaveLinesFromOutput(turn.output);
    if (lines.length != beat.lines.length) return false;
    for (var j = 0; j < lines.length; j++) {
      if (lines[j].text != beat.lines[j].text) return false;
    }
  }
  return true;
}

/// Injectable save store. Tests pass a temp directory or a memory store.
abstract class CafeSaveStore {
  Future<CafeOpeningSave?> load();

  Future<void> save(CafeOpeningSave save);

  Future<void> clear();
}

/// In-memory store for tests and for hosts that cannot write a directory.
class MemoryCafeSaveStore implements CafeSaveStore {
  CafeOpeningSave? _save;
  String? raw;

  @override
  Future<CafeOpeningSave?> load() async {
    final blob = raw;
    if (blob != null) return parseCafeOpeningSave(blob);
    return _save;
  }

  @override
  Future<void> save(CafeOpeningSave save) async {
    _save = save;
    raw = jsonEncode(save.toJson());
  }

  @override
  Future<void> clear() async {
    _save = null;
    raw = null;
  }
}

/// JSON file under an injectable directory. A missing or unreadable file is
/// treated as no save.
class FileCafeSaveStore implements CafeSaveStore {
  FileCafeSaveStore({required this.directory});

  /// Resolves the directory that holds [cafeSaveFileName].
  final Future<Directory> Function() directory;

  Future<File> _file() async {
    final dir = await directory();
    await dir.create(recursive: true);
    return File('${dir.path}${Platform.pathSeparator}$cafeSaveFileName');
  }

  @override
  Future<CafeOpeningSave?> load() async {
    try {
      final file = await _file();
      if (!await file.exists()) return null;
      return parseCafeOpeningSave(await file.readAsString());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(CafeOpeningSave save) async {
    try {
      final file = await _file();
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(save.toJson()), flush: true);
      if (await file.exists()) {
        await file.delete();
      }
      await tmp.rename(file.path);
    } catch (_) {
      // A failed write must not stop the scene.
    }
  }

  @override
  Future<void> clear() async {
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
      final tmp = File('${file.path}.tmp');
      if (await tmp.exists()) await tmp.delete();
    } catch (_) {
      // Clearing is best-effort.
    }
  }
}

/// App-private support directory from path_provider, then a `saves` folder.
Future<Directory> defaultCafeSaveDirectory() async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}${Platform.pathSeparator}saves');
}

CafeSaveStore defaultCafeSaveStore() {
  return FileCafeSaveStore(directory: defaultCafeSaveDirectory);
}
