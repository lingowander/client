// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import 'cafe_debug_types.dart';

CafeDebugControl? _active;

/// Binds 127.0.0.1, and ::1 when the host allows it. Never binds a public
/// interface. Callers must already have checked [cafeDebugControlAllowed].
Future<CafeDebugControl?> openCafeDebugListener({int? port}) async {
  await _active?.close();
  _active = null;
  final selected = _resolvePort(port);
  HttpServer? v4;
  HttpServer? v6;
  try {
    v4 = await HttpServer.bind(InternetAddress.loopbackIPv4, selected);
    if (!_isLoopback(v4.address)) {
      throw StateError('调试输入没有绑在环回地址');
    }
    try {
      v6 = await HttpServer.bind(InternetAddress.loopbackIPv6, v4.port);
      if (!_isLoopback(v6.address)) {
        await v6.close(force: true);
        v6 = null;
      }
    } catch (error) {
      debugPrint('语遇调试输入未监听 ::1：$error');
      v6 = null;
    }
    final server = v4;
    final discoveryPath = _writeDiscovery(server.port);
    var closed = false;
    final control = CafeDebugControl(
      port: server.port,
      host: '127.0.0.1',
      discoveryPath: discoveryPath,
      ipv6: v6 != null,
      close: () async {
        if (closed) return;
        closed = true;
        await _close(server, v6, discoveryPath);
      },
    );
    final queue = _InputQueue();
    v4.listen(queue.enqueue, onError: _logSocketError);
    v6?.listen(queue.enqueue, onError: _logSocketError);
    _active = control;
    debugPrint('语遇调试输入：POST ${control.inputUrl}');
    if (discoveryPath != null) {
      debugPrint('语遇调试输入地址文件：$discoveryPath');
    }
    return control;
  } catch (error) {
    debugPrint('语遇调试输入没有打开：$error');
    await v6?.close(force: true);
    await v4?.close(force: true);
    return null;
  }
}

/// The listener is bound to a loopback address. A request is accepted only
/// when the client address is loopback as well.
bool cafeDebugRemoteIsLoopback(InternetAddress? remote) {
  return remote != null && remote.isLoopback;
}

bool _isLoopback(InternetAddress address) => address.isLoopback;

int _resolvePort(int? requested) {
  if (requested != null) return requested;
  final raw = Platform.environment['LINGOWANDER_DEBUG_PORT'];
  if (raw == null || raw.trim().isEmpty) return kCafeDebugPort;
  final parsed = int.tryParse(raw.trim());
  if (parsed == null || parsed < 0 || parsed > 65535) {
    debugPrint('LINGOWANDER_DEBUG_PORT 无法解析（$raw），改用 $kCafeDebugPort');
    return kCafeDebugPort;
  }
  return parsed;
}

String _discoveryFilePath() {
  final override = Platform.environment['LINGOWANDER_DEBUG_FILE'];
  if (override != null && override.isNotEmpty) return override;
  final tmp = Platform.environment['TMPDIR'];
  if (tmp == null || tmp.isEmpty) return '/tmp/lingowander-cafe-debug.json';
  final separator = tmp.endsWith('/') || tmp.endsWith(r'\') ? '' : '/';
  return '$tmp${separator}lingowander-cafe-debug.json';
}

String? _writeDiscovery(int port) {
  final path = _discoveryFilePath();
  try {
    File(path).writeAsStringSync(
      jsonEncode({
        'host': '127.0.0.1',
        'port': port,
        'url': 'http://127.0.0.1:$port/input',
      }),
    );
    return path;
  } catch (error) {
    debugPrint('语遇调试输入未能写下地址文件：$error');
    return null;
  }
}

Future<void> _close(
  HttpServer v4,
  HttpServer? v6,
  String? discoveryPath,
) async {
  final port = v4.port;
  if (_active?.port == port) _active = null;
  await v4.close(force: true);
  await v6?.close(force: true);
  if (discoveryPath == null) return;
  try {
    final file = File(discoveryPath);
    if (!file.existsSync()) return;
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is Map && decoded['port'] == port) {
      file.deleteSync();
    }
  } catch (error) {
    debugPrint('语遇调试输入未能删除地址文件：$error');
  }
}

void _logSocketError(Object error, StackTrace stack) {
  debugPrint('语遇调试输入套接字错误：$error');
}

class _InputQueue {
  Future<void> _tail = Future<void>.value();

  void enqueue(HttpRequest request) {
    _tail = _tail.then<void>((_) => _handle(request)).catchError((
      Object error,
      StackTrace stack,
    ) {
      debugPrint('语遇调试输入失败：$error');
    });
  }

  Future<void> _handle(HttpRequest request) async {
    var replied = false;
    Future<void> reply(int status, Map<String, Object?> body) async {
      if (replied) return;
      replied = true;
      await _reply(request, status, body);
    }

    try {
      final allowed = cafeDebugRemoteIsLoopback(
        request.connectionInfo?.remoteAddress,
      );
      if (!allowed) {
        await reply(HttpStatus.forbidden, {'ok': false, 'error': '仅限本机环回'});
        return;
      }
      if (request.method != 'POST' || request.uri.path != '/input') {
        await reply(HttpStatus.notFound, {
          'ok': false,
          'error': '只接受 POST /input',
        });
        return;
      }
      final body = await _readBody(request);
      final Object? decoded;
      try {
        decoded = jsonDecode(body);
      } on FormatException {
        await reply(HttpStatus.badRequest, {
          'ok': false,
          'error': '请求体不是 JSON',
        });
        return;
      }
      final CafeDebugCommand command;
      try {
        command = parseCafeDebugCommand(decoded);
      } on FormatException catch (error) {
        await reply(HttpStatus.badRequest, {
          'ok': false,
          'error': error.message,
        });
        return;
      }
      final target = CafeDebugHub.target;
      if (target == null) {
        await reply(HttpStatus.conflict, {
          'ok': false,
          'action': command.action,
          'error': '场面还没准备好',
        });
        return;
      }
      try {
        await target.perform(command);
      } on CafeDebugReject catch (error) {
        await reply(HttpStatus.conflict, {
          'ok': false,
          'action': command.action,
          'error': error.message,
        });
        return;
      }
      await _waitForFrame();
      debugPrint('语遇调试输入已交入：${command.action}');
      await reply(HttpStatus.ok, {'ok': true, 'action': command.action});
    } on FormatException catch (error) {
      await reply(HttpStatus.badRequest, {'ok': false, 'error': error.message});
    } catch (error) {
      await reply(HttpStatus.internalServerError, {
        'ok': false,
        'error': '$error',
      });
    }
  }
}

Future<String> _readBody(HttpRequest request) async {
  final builder = BytesBuilder(copy: false);
  var total = 0;
  await for (final chunk in request) {
    total += chunk.length;
    if (total > 8192) {
      throw const FormatException('请求体过大');
    }
    builder.add(chunk);
  }
  return utf8.decode(builder.takeBytes());
}

Future<void> _reply(
  HttpRequest request,
  int status,
  Map<String, Object?> body,
) async {
  final response = request.response;
  response.statusCode = status;
  response.headers.contentType = ContentType.json;
  response.write(jsonEncode(body));
  await response.close();
}

/// Live windows paint before the script is told it can screenshot.
/// Widget tests pump their own frames, so this returns immediately there.
Future<void> _waitForFrame() {
  final binding = WidgetsBinding.instance;
  if (binding is! WidgetsFlutterBinding) return Future<void>.value();
  final completer = Completer<void>();
  binding.addPostFrameCallback((_) {
    if (!completer.isCompleted) completer.complete();
  });
  binding.scheduleFrame();
  return completer.future.timeout(
    const Duration(milliseconds: 300),
    onTimeout: () {},
  );
}
