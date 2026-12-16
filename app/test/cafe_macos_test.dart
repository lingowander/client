// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/story/cafe_audio.dart';
import 'package:lingowander/features/story/cafe_chrome.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    _mock(SystemChannels.platform, (call) async => null);
  });

  tearDown(() {
    _mock(const MethodChannel(kCafeAudioChannel), null);
    _mock(const MethodChannel(kCafeWindowChannel), null);
    _mock(SystemChannels.platform, null);
  });

  test('platform branch keeps Android immersive and adds macOS fullscreen', () {
    const expected = <TargetPlatform, (CafeAudioRoute, bool)>{
      TargetPlatform.macOS: (CafeAudioRoute.channel, true),
      TargetPlatform.android: (CafeAudioRoute.channel, false),
      TargetPlatform.linux: (CafeAudioRoute.silent, false),
      TargetPlatform.windows: (CafeAudioRoute.silent, false),
      TargetPlatform.iOS: (CafeAudioRoute.silent, false),
    };
    for (final entry in expected.entries) {
      final host = cafeHostKind(platform: entry.key);
      final plan = cafeChromePlan(host);
      expect(
        cafeAudioRoute(platform: entry.key),
        entry.value.$1,
        reason: '${entry.key}',
      );
      expect(plan.lockLandscape, isTrue, reason: '${entry.key}');
      expect(plan.immersiveBars, isTrue, reason: '${entry.key}');
      expect(
        plan.enterMacosLandscapeFullscreen,
        entry.value.$2,
        reason: '${entry.key}',
      );
    }
  });

  test(
    'macOS chrome asks for landscape fullscreen and still locks landscape',
    () async {
      final platformCalls = <MethodCall>[];
      final windowCalls = <MethodCall>[];
      _mock(SystemChannels.platform, (call) async {
        platformCalls.add(call);
        return null;
      });
      _mock(const MethodChannel(kCafeWindowChannel), (call) async {
        windowCalls.add(call);
        return null;
      });

      await applyCafeChrome(host: cafeHostKind(platform: TargetPlatform.macOS));

      expect(windowCalls.map((call) => call.method), [
        kEnterLandscapeFullscreen,
      ]);
      expect(_orientationNames(platformCalls), [
        'DeviceOrientation.landscapeLeft',
        'DeviceOrientation.landscapeRight',
      ]);
      expect(
        platformCalls.any(
          (call) =>
              call.method == 'SystemChrome.setEnabledSystemUIMode' &&
              call.arguments == 'SystemUiMode.immersiveSticky',
        ),
        isTrue,
      );
    },
  );

  test('android chrome does not call the macOS window channel', () async {
    final platformCalls = <MethodCall>[];
    final windowCalls = <MethodCall>[];
    _mock(SystemChannels.platform, (call) async {
      platformCalls.add(call);
      return null;
    });
    _mock(const MethodChannel(kCafeWindowChannel), (call) async {
      windowCalls.add(call);
      return null;
    });

    await applyCafeChrome(host: cafeHostKind(platform: TargetPlatform.android));

    expect(windowCalls, isEmpty);
    expect(_orientationNames(platformCalls), [
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);
    expect(
      platformCalls.any(
        (call) => call.method == 'SystemChrome.setEnabledSystemUIMode',
      ),
      isTrue,
    );
  });

  test('macOS chrome finishes when the runner has no window channel', () async {
    await applyCafeChrome(host: CafeHostKind.macOS);
  });

  test('playAdvance completes when the host has no player', () async {
    final missing = CafeAudio(
      player: _ThrowingPlayer(MissingPluginException('no player')),
    );
    await missing.playAdvance();

    final rejected = CafeAudio(
      player: _ThrowingPlayer(
        PlatformException(code: 'play', message: 'rejected'),
      ),
    );
    await rejected.playAdvance();

    final channel = CafeAudio(route: CafeAudioRoute.channel);
    await channel.playAdvance();
  });

  test('macOS and Android deliver the wav on the shared channel', () async {
    for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
      final calls = <MethodCall>[];
      _mock(const MethodChannel(kCafeAudioChannel), (call) async {
        calls.add(call);
        return null;
      });
      final audio = CafeAudio(route: cafeAudioRoute(platform: platform));
      await audio.playAdvance();
      expect(calls, hasLength(1), reason: '$platform');
      expect(calls.single.method, 'playWav');
      final bytes = _asBytes(calls.single.arguments);
      expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
    }
  });

  test('hosts without a player do not open the audio channel', () async {
    var called = false;
    _mock(const MethodChannel(kCafeAudioChannel), (call) async {
      called = true;
      return null;
    });
    final audio = CafeAudio(
      route: cafeAudioRoute(platform: TargetPlatform.linux),
    );
    await audio.playAdvance();
    expect(called, isFalse);
  });

  testWidgets('macOS opening still shows the line when the player is missing', (
    tester,
  ) async {
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await _open(tester);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.text('播放提示音'), findsOneWidget);
  });

  testWidgets('macOS opening enters fullscreen and sends the blip', (
    tester,
  ) async {
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final windowCalls = <MethodCall>[];
    final audioCalls = <MethodCall>[];
    _mock(const MethodChannel(kCafeWindowChannel), (call) async {
      windowCalls.add(call);
      return null;
    });
    _mock(const MethodChannel(kCafeAudioChannel), (call) async {
      audioCalls.add(call);
      return null;
    });

    await _open(tester);
    for (var i = 0; i < 20 && audioCalls.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(windowCalls.map((call) => call.method), [kEnterLandscapeFullscreen]);
    expect(audioCalls, isNotEmpty);
    expect(audioCalls.first.method, 'playWav');
    final bytes = _asBytes(audioCalls.first.arguments);
    expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
  });

  test(
    'macOS runner covers the display, fullscreens, and plays without a mic',
    () {
      final root = _repoRoot();
      final swift = File(
        _join(root, ['app', 'macos', 'Runner', 'MainFlutterWindow.swift']),
      ).readAsStringSync();
      expect(swift, contains(kCafeAudioChannel));
      expect(swift, contains(kCafeWindowChannel));
      expect(swift, contains(kEnterLandscapeFullscreen));
      expect(swift, contains('playWav'));
      expect(swift, contains('AVAudioPlayer'));
      expect(swift, contains('screen.frame'));
      expect(swift, contains('toggleFullScreen'));
      expect(swift, contains('fullscreenRequested'));
      expect(swift, contains('styleMask.contains(.fullScreen)'));
      expect(swift, isNot(contains('AVCapture')));
      expect(swift, isNot(contains('AVAudioRecorder')));
      expect(swift, isNot(contains('requestRecordPermission')));
      expect(swift, isNot(contains('audio-input')));

      final xib = File(
        _join(root, ['app', 'macos', 'Runner', 'Base.lproj', 'MainMenu.xib']),
      ).readAsStringSync();
      expect(xib, contains('resizable="YES"'));

      final plist = File(_join(root, ['app', 'macos', 'Runner', 'Info.plist']))
          .readAsStringSync();
      expect(plist, isNot(contains('NSMicrophoneUsageDescription')));

      for (final name in [
        'DebugProfile.entitlements',
        'Release.entitlements',
      ]) {
        final entitlements = File(_join(root, ['app', 'macos', 'Runner', name]))
            .readAsStringSync();
        expect(entitlements, isNot(contains('audio-input')), reason: name);
        expect(entitlements, isNot(contains('microphone')), reason: name);
      }

      final activity = File(
        _join(root, [
          'app',
          'android',
          'app',
          'src',
          'main',
          'kotlin',
          'com',
          'lingowander',
          'lingowander',
          'MainActivity.kt',
        ]),
      ).readAsStringSync();
      expect(activity, contains('MediaPlayer'));
      expect(activity, contains('playWav'));
      expect(activity, contains(kCafeAudioChannel));
      expect(activity, isNot(contains('AVAudioPlayer')));
      expect(activity, isNot(contains(kCafeWindowChannel)));
    },
  );
}

void _mock(
  MethodChannel channel,
  Future<Object?>? Function(MethodCall call)? handler,
) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, handler);
}

List<String> _orientationNames(List<MethodCall> calls) {
  final orientations = calls.firstWhere(
    (call) => call.method == 'SystemChrome.setPreferredOrientations',
  );
  return (orientations.arguments as List).map((item) => '$item').toList();
}

Uint8List _asBytes(Object? value) {
  if (value is Uint8List) return value;
  if (value is List) return Uint8List.fromList(value.cast<int>());
  fail('playWav 参数是 ${value.runtimeType}');
}

class _ThrowingPlayer implements CafeWavPlayer {
  _ThrowingPlayer(this.error);

  final Object error;

  @override
  Future<void> playWav(Uint8List wav) async {
    throw error;
  }
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(LingowanderApp(key: UniqueKey()));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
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
