// SPDX-License-Identifier: GPL-3.0-only

import 'package:lingo_protocol/lingo_protocol.dart';

export 'package:lingo_protocol/lingo_protocol.dart' show LangPair;

/// 纯游戏是 `src` 与 `tgt` 相同。字段名和取值规则跟 lingo_protocol 的 `pair` 一致。
extension LangPairBuckets on LangPair {
  bool get isPureGame => src == tgt;
}
