// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
import 'package:lingowander/features/story/cafe_debug_control.dart';
import 'package:lingowander/features/story/cafe_debug_listener.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });

  test('the channel stays off outside debug', () async {
    expect(kReleaseMode, isFalse);
    expect(cafeDebugControlAllowed(), isTrue);
    expect(
      cafeDebugControlAllowed(debugMode: true, releaseMode: false),
      isTrue,
    );
    expect(
      cafeDebugControlAllowed(debugMode: false, releaseMode: false),
      isFalse,
    );
    expect(
      cafeDebugControlAllowed(debugMode: true, releaseMode: true),
      isFalse,
    );
    expect(
      cafeDebugControlAllowed(debugMode: false, releaseMode: true),
      isFalse,
    );
    expect(await startCafeDebugControl(enabled: false), isNull);

    final root = _repoRoot();
    final mainSource = File(_join(root, ['app', 'lib', 'main.dart']))
        .readAsStringSync();
    final call = mainSource.indexOf('startCafeDebugControl()');
    final guard = mainSource.lastIndexOf('if (kDebugMode)', call);
    expect(call, greaterThan(0));
    expect(guard, greaterThanOrEqualTo(0));
    expect(mainSource.indexOf('runApp'), greaterThan(call));

    final controlSource = File(
      _join(root, [
        'app',
        'lib',
        'features',
        'story',
        'cafe_debug_control.dart',
      ]),
    ).readAsStringSync();
    expect(
      controlSource,
      contains('if (!enabled || !cafeDebugControlAllowed())'),
    );

    final pageSource = File(
      _join(root, [
        'app',
        'lib',
        'features',
        'story',
        'cafe_opening_page.dart',
      ]),
    ).readAsStringSync();
    final register = pageSource.indexOf('CafeDebugHub.register');
    expect(
      pageSource.lastIndexOf('if (kDebugMode)', register),
      greaterThanOrEqualTo(0),
    );

    final release = File(
      _join(root, ['app', 'macos', 'Runner', 'Release.entitlements']),
    ).readAsStringSync();
    final debug = File(
      _join(root, ['app', 'macos', 'Runner', 'DebugProfile.entitlements']),
    ).readAsStringSync();
    expect(release, isNot(contains('com.apple.security.network.server')));
    expect(debug, contains('com.apple.security.network.server'));
  });

  test('commands parse the input actions and reject bad bodies', () {
    final choice = parseCafeDebugCommand({
      'action': 'choice',
      'index': 1,
      'id': 'c1',
    });
    expect(choice.action, 'choice');
    expect(choice.index, 1);
    expect(choice.id, 'c1');
    expect(parseCafeDebugCommand({'action': 'number', 'n': 2.0}).number, 2);
    expect(
      parseCafeDebugCommand({'action': 'type', 'text': 'Thanks.'}).text,
      'Thanks.',
    );
    expect(parseCafeDebugCommand({'action': 'voice'}).action, 'voice');
    expect(parseCafeDebugCommand({'action': 'restart'}).action, 'restart');

    expect(() => parseCafeDebugCommand(['choice']), throwsFormatException);
    expect(() => parseCafeDebugCommand({'n': 1}), throwsFormatException);
    expect(
      () => parseCafeDebugCommand({'action': 'state'}),
      throwsFormatException,
    );
    expect(
      () => parseCafeDebugCommand({'action': 'choice'}),
      throwsFormatException,
    );
    expect(
      () => parseCafeDebugCommand({'action': 'type'}),
      throwsFormatException,
    );
    expect(
      () => parseCafeDebugCommand({'action': 'number'}),
      throwsFormatException,
    );
    expect(
      () => parseCafeDebugCommand({'action': 'choice', 'index': '1'}),
      throwsFormatException,
    );
  });

  test('only a loopback client is accepted', () {
    expect(cafeDebugRemoteIsLoopback(InternetAddress.loopbackIPv4), isTrue);
    expect(cafeDebugRemoteIsLoopback(InternetAddress.loopbackIPv6), isTrue);
    expect(
      cafeDebugRemoteIsLoopback(InternetAddress.tryParse('10.1.2.3')),
      isFalse,
    );
    expect(cafeDebugRemoteIsLoopback(null), isFalse);
  });

  test('the listener binds loopback and only acknowledges input', () async {
    final control = await startCafeDebugControl(enabled: true, port: 0);
    expect(control, isNotNull);
    addTearDown(control!.close);
    expect(control.host, '127.0.0.1');
    expect(control.port, greaterThan(0));
    expect(control.inputUrl, 'http://127.0.0.1:${control.port}/input');

    final discovery = File(control.discoveryPath!);
    final written = jsonDecode(discovery.readAsStringSync()) as Map;
    expect(written['port'], control.port);
    expect(written['host'], '127.0.0.1');
    expect(written['url'], control.inputUrl);

    final missing = await _post(control, {'action': 'restart'});
    expect(missing.status, 409);
    expect(missing.json['ok'], isFalse);
    expect(missing.json['error'], '场面还没准备好');
    _expectNoScene(missing.raw);

    final notJson = await _postRaw(control, '/input', 'hello');
    expect(notJson.status, 400);
    expect(notJson.json['error'], '请求体不是 JSON');
    _expectNoScene(notJson.raw);

    final get = await _postRaw(control, '/state', '{}', method: 'GET');
    expect(get.status, 404);
    expect(get.json['error'], '只接受 POST /input');
    _expectNoScene(get.raw);

    final target = _RecordingTarget();
    CafeDebugHub.register(target);
    addTearDown(() => CafeDebugHub.unregister(target));

    final choice = await _post(control, {'action': 'choice', 'id': 'c1'});
    _expectAck(choice, 'choice');
    expect(target.commands.single.id, 'c1');
    expect(target.commands.single.action, 'choice');

    final typed = await _post(control, {'action': 'type', 'text': 'Thanks.'});
    _expectAck(typed, 'type');
    expect(target.commands.last.text, 'Thanks.');

    if (control.ipv6) {
      final viaIp6 = await _post(control, {
        'action': 'voice',
      }, host: InternetAddress.loopbackIPv6.address);
      _expectAck(viaIp6, 'voice');
    }

    target.reject = CafeDebugReject('没有这个选项');
    final rejected = await _post(control, {'action': 'choice', 'index': 9});
    expect(rejected.status, 409);
    expect(rejected.json['ok'], isFalse);
    expect(rejected.json['action'], 'choice');
    expect(rejected.json['error'], '没有这个选项');
    _expectNoScene(rejected.raw);

    await control.close();
    expect(discovery.existsSync(), isFalse);
  });

  testWidgets('choice, a choice number, and typed text finish the scene', (
    tester,
  ) async {
    final control = await _listen(tester);
    await _open(tester);

    final missing = await _act(tester, control, {
      'action': 'choice',
      'index': 9,
    });
    expect(missing.status, 409);
    expect(missing.json['ok'], isFalse);
    expect(find.textContaining('你：'), findsNothing);

    final choice = await _act(tester, control, {
      'action': 'choice',
      'text': 'An iced latte, please.',
    });
    _expectAck(choice, 'choice');
    await _until(tester, find.textContaining('你：An iced latte, please.'));
    await _until(tester, find.textContaining('Do you want anything else'));

    final number = await _act(tester, control, {'action': 'number', 'n': 1});
    _expectAck(number, 'number');
    await _until(tester, find.textContaining('你：No sugar, please.'));
    await _until(tester, find.textContaining('Iced latte, no sugar'));

    final typed = await _act(tester, control, {
      'action': 'type',
      'text': 'Thanks.',
    });
    _expectAck(typed, 'type');
    await _until(tester, find.textContaining('你：Thanks.'));
    await _until(tester, find.byKey(const Key('cafe-done')));
    expect(find.text('这一场到这里。'), findsOneWidget);

    final afterEnd = await _act(tester, control, {
      'action': 'type',
      'text': 'Hello again.',
    });
    expect(afterEnd.status, 409);
    expect(find.textContaining('你：Hello again.'), findsNothing);

    // The test asset bundle completes its futures in the test zone. A second
    // load from the HTTP handler's real zone does not resume those futures
    // until the test pumps, and the test cannot pump while it waits on the
    // socket. Drop the cache so this reload starts in the handler zone.
    rootBundle.clear();
    final restart = await _act(tester, control, {'action': 'restart'});
    _expectAck(restart, 'restart');
    await _until(
      tester,
      find.textContaining('Morning. The window seat is free'),
    );
    expect(find.textContaining('你：Thanks.'), findsNothing);
    expect(find.byKey(const Key('cafe-done')), findsNothing);
    expect(find.byKey(const Key('cafe-field')), findsOneWidget);
  });

  testWidgets('mock voice fills the field through the same hold-to-talk path', (
    tester,
  ) async {
    final control = await _listen(tester);
    await _open(tester);

    final voice = await _act(tester, control, {'action': 'voice'});
    _expectAck(voice, 'voice');
    await tester.pump();
    expect(_fieldText(tester), 'An iced latte, please.');
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.textContaining('Do you want anything else'), findsNothing);
    expect(find.textContaining('你：'), findsNothing);
    expect(find.textContaining('mock 识别'), findsOneWidget);

    await _send(tester);
    await _until(tester, find.textContaining('你：An iced latte, please.'));
    await _until(tester, find.textContaining('Do you want anything else'));

    await _act(tester, control, {'action': 'choice', 'index': 1});
    await _until(tester, find.textContaining('Iced latte, no sugar'));

    final closing = await _act(tester, control, {'action': 'voice'});
    _expectAck(closing, 'voice');
    await tester.pump();
    expect(_fieldText(tester), 'Thanks.');
    expect(find.textContaining('你：Thanks.'), findsNothing);
    expect(find.byKey(const Key('cafe-done')), findsNothing);

    await _send(tester);
    await _until(tester, find.textContaining('你：Thanks.'));
    await _until(tester, find.byKey(const Key('cafe-done')));
  });
}

class _RealHttp extends HttpOverrides {}

class _RecordingTarget implements CafeDebugTarget {
  final List<CafeDebugCommand> commands = [];
  CafeDebugReject? reject;

  @override
  Future<void> perform(CafeDebugCommand command) async {
    commands.add(command);
    final rejected = reject;
    if (rejected != null) throw rejected;
  }
}

class _Reply {
  const _Reply(this.status, this.raw, this.json);

  final int status;
  final String raw;
  final Map<String, Object?> json;
}

Future<CafeDebugControl> _listen(WidgetTester tester) async {
  final control = await tester.runAsync(
    () => startCafeDebugControl(enabled: true, port: 0),
  );
  if (control == null) fail('调试输入没有打开');
  addTearDown(control.close);
  return control;
}

Future<_Reply> _act(
  WidgetTester tester,
  CafeDebugControl control,
  Map<String, Object?> body,
) {
  return tester.runAsync(() => _post(control, body)).then((reply) {
    if (reply == null) throw StateError('调试输入没有返回');
    return reply;
  });
}

Future<_Reply> _post(
  CafeDebugControl control,
  Map<String, Object?> body, {
  String host = '127.0.0.1',
}) {
  return _postRaw(control, '/input', jsonEncode(body), host: host);
}

Future<_Reply> _postRaw(
  CafeDebugControl control,
  String path,
  String body, {
  String method = 'POST',
  String host = '127.0.0.1',
}) async {
  // Widget tests replace HttpClient with a stub that never connects.
  final client = _RealHttp().createHttpClient(null);
  try {
    final request = await client.open(method, host, control.port, path);
    if (method != 'GET') {
      request.headers.contentType = ContentType.json;
      request.write(body);
    }
    final response = await request.close().timeout(const Duration(seconds: 10));
    final raw = await utf8.decoder.bind(response).join();
    final decoded = jsonDecode(raw);
    return _Reply(
      response.statusCode,
      raw,
      (decoded as Map).cast<String, Object?>(),
    );
  } finally {
    client.close(force: true);
  }
}

void _expectAck(_Reply reply, String action) {
  expect(reply.status, 200);
  expect(reply.json, {'ok': true, 'action': action});
  _expectNoScene(reply.raw);
}

void _expectNoScene(String raw) {
  expect(raw, isNot(contains('Morning')));
  expect(raw, isNot(contains('Thanks')));
  expect(raw, isNot(contains('你')));
  expect(raw, isNot(contains('lines')));
  expect(raw, isNot(contains('choices')));
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    LingowanderApp(key: UniqueKey(), saveStore: MemoryCafeSaveStore()),
  );
  await _until(tester, find.byKey(const Key('skeleton-confirm')));
  await tester.tap(find.byKey(const Key('skeleton-confirm')));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
}

Future<void> _send(WidgetTester tester) async {
  final send = find.byKey(const Key('cafe-send'));
  await tester.ensureVisible(send);
  await tester.tap(send);
}

String _fieldText(WidgetTester tester) {
  return tester
      .widget<TextField>(find.byKey(const Key('cafe-field')))
      .controller!
      .text;
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('未出现 $finder');
}

String _repoRoot() {
  var dir = Directory.current.absolute;
  while (true) {
    final marker = File(_join(dir.path, ['prompts', 'manifest.json']));
    if (marker.existsSync()) return dir.path;
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('找不到仓库根目录');
    }
    dir = parent;
  }
}

String _join(String root, List<String> parts) {
  var path = root;
  for (final part in parts) {
    path = '$path${Platform.pathSeparator}$part';
  }
  return path;
}
