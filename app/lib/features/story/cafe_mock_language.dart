// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_core/lingo_core.dart';
import 'package:lingo_protocol/lingo_protocol.dart';

import '../settings/language_settings.dart';

/// Rewrites a mock cafe turn into the active target language.
///
/// The default pair `zh→en` keeps the existing English mock, including any
/// `translation` already on the line. Other launch pairs use fixed text
/// marked as mock. This does not call a model.
PlayedTurn localizeCafeTurn(
  PlayedTurn turn, {
  required LangPair pair,
  required int turnIndex,
}) {
  if (pair.src == kDefaultLanguagePair.src &&
      pair.tgt == kDefaultLanguagePair.tgt) {
    return turn;
  }
  final script = _scriptFor(pair, turnIndex);
  final output = Map<String, dynamic>.from(turn.output);
  output['pair'] = pair.toJson();
  output['lines'] = [
    for (var i = 0; i < script.lines.length; i++)
      _lineMap(turn, i, script.lines[i], pair.tgt),
  ];
  if (script.choices.isEmpty) {
    output.remove('choices');
  } else {
    output['choices'] = [
      for (var i = 0; i < script.choices.length; i++)
        _choiceMap(turn, i, script.choices[i], pair.tgt),
    ];
  }
  return PlayedTurn(
    output: output,
    display: renderNpc(output),
    resolved: turn.resolved,
    playerInput: turn.playerInput,
    record: turn.record,
  );
}

Map<String, dynamic> _lineMap(
  PlayedTurn turn,
  int index,
  String text,
  String lang,
) {
  final raw = turn.output['lines'];
  final source = raw is List && index < raw.length && raw[index] is Map
      ? Map<String, dynamic>.from(raw[index] as Map)
      : <String, dynamic>{'line_id': 'l${index + 1}', 'expression': 'neutral'};
  source['lang'] = lang;
  source['text'] = text;
  source.remove('translation');
  return source;
}

Map<String, dynamic> _choiceMap(
  PlayedTurn turn,
  int index,
  String text,
  String lang,
) {
  final raw = turn.output['choices'];
  final source = raw is List && index < raw.length && raw[index] is Map
      ? Map<String, dynamic>.from(raw[index] as Map)
      : <String, dynamic>{'id': 'c${index + 1}', 'intent': 'mock'};
  source['lang'] = lang;
  source['text'] = text;
  return source;
}

class _MockBeat {
  const _MockBeat({required this.lines, this.choices = const []});

  final List<String> lines;
  final List<String> choices;
}

_MockBeat _scriptFor(LangPair pair, int turnIndex) {
  final beats = pair.tgt == 'zh' ? _zhBeats(pair) : _enPureBeats();
  if (turnIndex < 0) return beats.first;
  if (turnIndex >= beats.length) return beats.last;
  return beats[turnIndex];
}

List<_MockBeat> _zhBeats(LangPair pair) {
  final tag = pair.src == pair.tgt ? 'mock 纯游戏' : 'mock';
  return [
    _MockBeat(
      lines: ['$tag：早上好。靠窗的位子空着，你想坐就坐。', '$tag：准备好了就可以点单。'],
      choices: ['$tag：请给我一杯冰拿铁。', '$tag：你有什么推荐？'],
    ),
    _MockBeat(
      lines: ['$tag：冰拿铁。还要别的吗？'],
      choices: ['$tag：不要糖。', '$tag：换成燕麦奶。'],
    ),
    _MockBeat(lines: ['$tag：冰拿铁，不加糖。我会记住。', '$tag：门边的海报不见了，昨天还在。']),
    _MockBeat(lines: ['$tag：靠窗的位子给你留着。想来就来。']),
  ];
}

List<_MockBeat> _enPureBeats() {
  const tag = 'mock';
  return [
    _MockBeat(
      lines: [
        '$tag: Morning. The window seat is free, if you want it.',
        '$tag: I can take your order whenever you are ready.',
      ],
      choices: ['$tag: An iced latte, please.', '$tag: What do you recommend?'],
    ),
    _MockBeat(
      lines: ['$tag: An iced latte. Do you want anything else with it?'],
      choices: ['$tag: No sugar, please.', '$tag: With oat milk, please.'],
    ),
    _MockBeat(
      lines: [
        '$tag: Iced latte, no sugar. I will remember that.',
        '$tag: The poster by the door is gone. It was there yesterday.',
      ],
    ),
    _MockBeat(
      lines: [
        "$tag: I'll keep the window seat for you. Come back whenever you like.",
      ],
    ),
  ];
}
