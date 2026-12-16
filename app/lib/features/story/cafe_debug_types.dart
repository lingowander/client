// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';

/// Actions a debug script can post. Each one calls the same handlers as the
/// on-screen controls. The channel does not describe the scene; look at a
/// screenshot after the call returns.
const cafeDebugInputActions = <String>{
  'choice',
  'type',
  'number',
  'voice',
  'restart',
};

/// Default IPv4 port. Override with `LINGOWANDER_DEBUG_PORT`.
const kCafeDebugPort = 8765;

/// Release is always off. Profile is off. Debug and widget tests are on.
bool cafeDebugControlAllowed({bool? debugMode, bool? releaseMode}) {
  if (releaseMode ?? kReleaseMode) return false;
  return debugMode ?? kDebugMode;
}

/// One input request. [index] and [number] are 1-based, matching the buttons
/// and the digits a player would type.
class CafeDebugCommand {
  const CafeDebugCommand({
    required this.action,
    this.id,
    this.index,
    this.text,
    this.number,
  });

  final String action;
  final String? id;
  final int? index;
  final String? text;
  final int? number;
}

/// The scene refused the input before running the player control.
class CafeDebugReject implements Exception {
  CafeDebugReject(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Registered by the cafe page while it is mounted in a debug build.
abstract class CafeDebugTarget {
  Future<void> perform(CafeDebugCommand command);
}

/// The listener calls [target]. The page registers itself.
class CafeDebugHub {
  static CafeDebugTarget? target;

  static void register(CafeDebugTarget value) {
    target = value;
  }

  static void unregister(CafeDebugTarget value) {
    if (identical(target, value)) target = null;
  }
}

/// A loopback listener that is open for this process.
class CafeDebugControl {
  CafeDebugControl({
    required this.port,
    required this.host,
    required this.discoveryPath,
    required this.ipv6,
    required this.close,
  });

  final int port;
  final String host;
  final String? discoveryPath;
  final bool ipv6;
  final Future<void> Function() close;

  String get inputUrl => 'http://$host:$port/input';
}

/// Parses a JSON object into a command. Does not run the game.
CafeDebugCommand parseCafeDebugCommand(Object? decoded) {
  if (decoded is! Map) {
    throw const FormatException('请求不是 JSON 对象');
  }
  final action = decoded['action'];
  if (action is! String || action.isEmpty) {
    throw const FormatException('缺少 action');
  }
  if (!cafeDebugInputActions.contains(action)) {
    throw FormatException('未知动作 $action');
  }
  final id = _optionalString(decoded['id'], 'id');
  final text = _optionalString(decoded['text'], 'text');
  final index = _optionalInt(decoded['index'], 'index');
  final number = _optionalInt(decoded['n'] ?? decoded['number'], 'n');
  switch (action) {
    case 'choice':
      final hasId = id != null && id.isNotEmpty;
      final hasText = text != null && text.trim().isNotEmpty;
      if (!hasId && index == null && !hasText) {
        throw const FormatException('choice 需要 id、index 或 text');
      }
    case 'type':
      if (text == null) throw const FormatException('type 需要 text');
    case 'number':
      if (number == null) throw const FormatException('number 需要 n');
    case 'voice':
    case 'restart':
      break;
  }
  return CafeDebugCommand(
    action: action,
    id: id,
    index: index,
    text: text,
    number: number,
  );
}

String? _optionalString(Object? value, String name) {
  if (value == null) return null;
  if (value is String) return value;
  throw FormatException('$name 必须是字符串');
}

int? _optionalInt(Object? value, String name) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is double && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw FormatException('$name 必须是整数');
}
