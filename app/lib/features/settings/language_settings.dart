// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_protocol/lingo_protocol.dart';

/// When a newly chosen language pair starts to affect mock dialogue.
enum EffectiveFrom {
  /// Apply on the player's next submit. Already shown lines stay.
  nextLine,

  /// Keep the current scene on the old pair. Apply when the next scene starts.
  nextScene,
}

/// First-launch cafe paths. `src == tgt` is pure game.
final kLaunchLanguagePairs = <LangPair>[
  LangPair(src: 'zh', tgt: 'en'),
  LangPair(src: 'en', tgt: 'zh'),
  LangPair(src: 'zh', tgt: 'zh'),
  LangPair(src: 'en', tgt: 'en'),
];

/// Default cafe pair on main: Chinese source, English target.
final kDefaultLanguagePair = kLaunchLanguagePairs.first;

/// In-memory language settings for the current app run. Not persisted.
class LanguageSettings {
  LanguageSettings({
    LangPair? selectedPair,
    this.effectiveFrom = EffectiveFrom.nextLine,
  }) : selectedPair = selectedPair ?? kDefaultLanguagePair;

  LangPair selectedPair;
  EffectiveFrom effectiveFrom;
}

String languagePairLabel(LangPair pair) {
  final src = languageName(pair.src);
  final tgt = languageName(pair.tgt);
  if (pair.src == pair.tgt) {
    return '$src＝$tgt（纯游戏）';
  }
  return '$src→$tgt';
}

String languageName(String code) {
  switch (code) {
    case 'zh':
      return '中文';
    case 'en':
      return '英语';
    default:
      return code;
  }
}

String languagePairKey(LangPair pair) => '${pair.src}-${pair.tgt}';

String effectiveFromLabel(EffectiveFrom value) {
  switch (value) {
    case EffectiveFrom.nextLine:
      return '下一句';
    case EffectiveFrom.nextScene:
      return '下一场';
  }
}
