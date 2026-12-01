// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math';

import 'package:lingo_protocol/lingo_protocol.dart';

/// Turn ids for one session.
///
/// [generateTurnId] is the protocol helper. One [Random] keeps a seeded
/// session deterministic: the same seed and the same number of calls produce
/// the same ids.
class TurnIds {
  TurnIds(int seed) : _random = Random(seed);

  final Random _random;

  String next() => generateTurnId(random: _random);
}
