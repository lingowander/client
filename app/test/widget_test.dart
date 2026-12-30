// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
import 'package:lingowander/features/story/cafe_audio.dart';
import 'package:lingowander/features/story/cafe_chrome.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The asset bundle caches the Future from the first test. A later test's
  // fake-async zone never resumes that already-completed Future, so the
  // opening stays on "正在开场…". Clearing the cache makes each test load again.
  setUp(() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });

  testWidgets('word choice then typing finishes the cafe opening', (
    tester,
  ) async {
    await _open(tester);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.text('建议：选字。打字、选字、按住说话都可以。'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Iced latte, no sugar'));
    expect(
      find.textContaining('The poster by the door is gone'),
      findsOneWidget,
    );
    expect(find.text('建议：打字。打字、选字、按住说话都可以。'), findsOneWidget);
    expect(find.byKey(const Key('cafe-choice-c1')), findsNothing);

    await _type(tester, 'Thanks.');
    await _until(tester, find.byKey(const Key('cafe-done')));
    expect(find.textContaining('keep the window seat for you'), findsOneWidget);
    expect(find.byKey(const Key('cafe-field')), findsNothing);
  });

  testWidgets('typing alone, including a choice number, finishes', (
    tester,
  ) async {
    await _open(tester);
    await _type(tester, '1');
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);

    await _type(tester, 'No sugar, please.');
    await _until(tester, find.textContaining('Iced latte, no sugar'));

    await _type(tester, 'Thanks.');
    await _until(tester, find.byKey(const Key('cafe-done')));
  });

  testWidgets('mock hold-to-talk fills the field and does not advance', (
    tester,
  ) async {
    await _open(tester);
    await _holdTalk(tester);
    expect(_fieldText(tester), 'An iced latte, please.');
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.textContaining('Do you want anything else'), findsNothing);
    expect(find.textContaining('你：'), findsNothing);
    expect(find.textContaining('mock 识别'), findsOneWidget);
    expect(find.byKey(const Key('cafe-voice-status')), findsOneWidget);
  });

  testWidgets('edited mock transcript advances only after send', (
    tester,
  ) async {
    await _open(tester);
    await _holdTalk(tester);
    expect(_fieldText(tester), 'An iced latte, please.');
    expect(find.textContaining('Do you want anything else'), findsNothing);

    await _type(tester, 'What do you recommend?');
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：What do you recommend?'), findsOneWidget);
    expect(find.textContaining('你：An iced latte, please.'), findsNothing);
  });

  testWidgets('unedited mock transcript advances after send', (tester) async {
    await _open(tester);
    await _holdTalk(tester);
    expect(_fieldText(tester), 'An iced latte, please.');
    expect(find.textContaining('Do you want anything else'), findsNothing);

    final send = find.byKey(const Key('cafe-send'));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(find.textContaining('mock 识别'), findsOneWidget);
  });

  testWidgets('the stage uses the cafe placeholder art', (tester) async {
    await _open(tester);
    final background = tester.widget<Image>(
      find.byKey(const Key('cafe-background')),
    );
    expect(
      (background.image as AssetImage).assetName,
      'assets/placeholder/bg_cafe_1920x1080.webp',
    );
    final sprite = tester.widget<Image>(find.byKey(const Key('cafe-sprite')));
    expect(
      (sprite.image as AssetImage).assetName,
      'assets/placeholder/mika_neutral.png',
    );
    final bytes = await rootBundle.load(
      'assets/placeholder/bg_cafe_1920x1080.webp',
    );
    final data = bytes.buffer.asUint8List(
      bytes.offsetInBytes,
      bytes.lengthInBytes,
    );
    expect(data.length, greaterThan(1000));
    expect(String.fromCharCodes(data.take(4)), 'RIFF');
  });

  testWidgets('dialogue overlays the full-screen stage', (tester) async {
    await _open(tester);
    final stage = tester.getRect(find.byKey(const Key('cafe-stage')));
    final background = tester.getRect(find.byKey(const Key('cafe-background')));
    final dialogue = tester.getRect(find.byKey(const Key('cafe-dialogue')));
    final view = tester.view.physicalSize / tester.view.devicePixelRatio;

    expect(stage.width, closeTo(view.width, 0.5));
    expect(stage.height, closeTo(view.height, 0.5));
    expect(background.width, closeTo(stage.width, 0.5));
    expect(background.height, closeTo(stage.height, 0.5));
    expect(view.width, greaterThan(view.height));

    final overlap = stage.intersect(dialogue);
    expect(overlap.width, closeTo(dialogue.width, 0.5));
    expect(overlap.height, closeTo(dialogue.height, 0.5));
    expect(dialogue.center.dy, greaterThan(stage.height * 0.45));
    expect(dialogue.height, lessThan(stage.height));

    final box = tester.widget<Material>(find.byKey(const Key('cafe-dialogue')));
    expect(box.color!.a, greaterThan(0.45));
    expect(box.color!.a, lessThan(0.9));

    final dialogueElement = tester.element(
      find.byKey(const Key('cafe-dialogue')),
    );
    Element? shared;
    dialogueElement.visitAncestorElements((ancestor) {
      if (ancestor.widget is! Stack) return true;
      final stage = find.descendant(
        of: find.byElementPredicate((element) => identical(element, ancestor)),
        matching: find.byKey(const Key('cafe-stage')),
      );
      if (stage.evaluate().isEmpty) return true;
      shared = ancestor;
      return false;
    });
    expect(shared, isNotNull);
  });

  testWidgets('opening and the play control emit the local blip', (
    tester,
  ) async {
    final clips = <Uint8List>[];
    await _open(tester, audio: CafeAudio(player: _ClipPlayer(clips)));
    for (var i = 0; i < 20 && clips.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(clips, isNotEmpty);
    expect(String.fromCharCodes(clips.first.take(4)), 'RIFF');
    expect(String.fromCharCodes(clips.first.sublist(8, 12)), 'WAVE');
    final played = clips.length;
    final button = find.byKey(const Key('cafe-sound'));
    expect(find.text('播放提示音'), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.tap(button);
    for (var i = 0; i < 20 && clips.length < played + 1; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(clips.length, played + 1);
  });

  testWidgets('the page locks landscape and asks for immersive bars', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          calls.add(call);
          return null;
        });
    await _open(tester);
    final orientations = calls.firstWhere(
      (call) => call.method == 'SystemChrome.setPreferredOrientations',
    );
    expect(
      (orientations.arguments as List).map((item) => '$item').toList(),
      kCafeLandscape.map((item) => item.toString()).toList(),
    );
    expect(
      calls.any(
        (call) =>
            call.method == 'SystemChrome.setEnabledSystemUIMode' &&
            call.arguments == 'SystemUiMode.immersiveSticky',
      ),
      isTrue,
    );
  });

  test('android launches landscape and does not ask for a microphone', () {
    final root = _repoRoot();
    final manifest = File(
      _join(root, [
        'app',
        'android',
        'app',
        'src',
        'main',
        'AndroidManifest.xml',
      ]),
    ).readAsStringSync();
    expect(manifest, contains('android:screenOrientation="sensorLandscape"'));
    expect(manifest, contains('android:appCategory="game"'));
    expect(
      manifest,
      contains('android.window.PROPERTY_COMPAT_ALLOW_RESTRICTED_RESIZABILITY'),
    );
    expect(manifest, isNot(contains('RECORD_AUDIO')));
    for (final variant in ['debug', 'profile']) {
      final extra = File(
        _join(root, [
          'app',
          'android',
          'app',
          'src',
          variant,
          'AndroidManifest.xml',
        ]),
      ).readAsStringSync();
      expect(extra, isNot(contains('RECORD_AUDIO')));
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
    expect(activity, contains('com.lingowander/cafe_audio'));
    expect(activity, contains('MediaPlayer'));
    expect(activity, contains('playWav'));
    expect(activity, isNot(contains('RECORD_AUDIO')));
    expect(kCafeLandscape, [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  });

  test('the advance blip is a local wav with a stated license', () {
    final root = _repoRoot();
    final wav = File(_join(root, ['assets', 'audio', 'cafe_advance.wav']))
        .readAsBytesSync();
    expect(wav.length, 20330);
    expect(String.fromCharCodes(wav.take(4)), 'RIFF');
    expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
    final rate = ByteData.sublistView(wav).getUint32(24, Endian.little);
    expect(rate, 22050);
    final note = File(_join(root, ['assets', 'audio', 'PROVENANCE.md']))
        .readAsStringSync();
    expect(note, contains('CC0-1.0'));
    expect(note, contains('cafe_advance.wav'));
    expect(
      note,
      contains(
        'f4097ba7cb3084838e48de33e84327b8889f451606634a609dd388b254e121ad',
      ),
    );
  });

  test('bundled cafe files match the repository sources', () async {
    final root = _repoRoot();
    const pairs = <String, List<String>>{
      'assets/prompts/manifest.json': ['prompts', 'manifest.json'],
      'assets/prompts/turn/cafe_opening_v0.1.0.md': [
        'prompts',
        'turn',
        'cafe_opening_v0.1.0.md',
      ],
      'assets/prompts/turn_analysis/cafe_opening_v0.1.0.md': [
        'prompts',
        'turn_analysis',
        'cafe_opening_v0.1.0.md',
      ],
      'assets/schema/common.schema.json': [
        'packages',
        'lingo_protocol',
        'schema',
        'common.schema.json',
      ],
      'assets/schema/turn_output.schema.json': [
        'packages',
        'lingo_protocol',
        'schema',
        'turn_output.schema.json',
      ],
      'assets/schema/turn_analysis.schema.json': [
        'packages',
        'lingo_protocol',
        'schema',
        'turn_analysis.schema.json',
      ],
      'assets/schema/weakness_plan.schema.json': [
        'packages',
        'lingo_protocol',
        'schema',
        'weakness_plan.schema.json',
      ],
      'assets/examples/turn_output/valid_cafe_opening.json': [
        'packages',
        'lingo_protocol',
        'examples',
        'turn_output',
        'valid_cafe_opening.json',
      ],
      'assets/examples/turn_output/valid_cafe_order_remembered.json': [
        'packages',
        'lingo_protocol',
        'examples',
        'turn_output',
        'valid_cafe_order_remembered.json',
      ],
      'assets/placeholder/bg_cafe_1920x1080.webp': [
        'assets',
        'placeholder',
        'bg_cafe_1920x1080.webp',
      ],
      'assets/placeholder/mika_smile.png': [
        'assets',
        'placeholder',
        'mika_smile.png',
      ],
      'assets/audio/cafe_advance.wav': ['assets', 'audio', 'cafe_advance.wav'],
    };
    for (final entry in pairs.entries) {
      final bundled = await rootBundle.load(entry.key);
      final source = File(_join(root, entry.value)).readAsBytesSync();
      expect(
        bundled.buffer.asUint8List(
          bundled.offsetInBytes,
          bundled.lengthInBytes,
        ),
        source,
        reason: entry.key,
      );
    }
  });
}

Future<void> _open(WidgetTester tester, {CafeAudio? audio}) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // A fresh key so each test mounts a new session. pumpWidget reuses State
  // when the root widget type and key stay the same.
  await tester.pumpWidget(
    LingowanderApp(
      key: UniqueKey(),
      audio: audio,
      saveStore: MemoryCafeSaveStore(),
    ),
  );
  await _until(tester, find.byKey(const Key('skeleton-confirm')));
  await tester.tap(find.byKey(const Key('skeleton-confirm')));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
}

Future<void> _type(WidgetTester tester, String text) async {
  final field = find.byKey(const Key('cafe-field'));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  final send = find.byKey(const Key('cafe-send'));
  await tester.ensureVisible(send);
  await tester.tap(send);
}

Future<void> _holdTalk(WidgetTester tester) async {
  final voice = find.byKey(const Key('cafe-voice'));
  await tester.ensureVisible(voice);
  final gesture = await tester.startGesture(tester.getCenter(voice));
  await tester.pump(const Duration(milliseconds: 40));
  await gesture.up();
  await tester.pump();
}

String _fieldText(WidgetTester tester) {
  return tester
      .widget<TextField>(find.byKey(const Key('cafe-field')))
      .controller!
      .text;
}

class _ClipPlayer implements CafeWavPlayer {
  _ClipPlayer(this.clips);

  final List<Uint8List> clips;

  @override
  Future<void> playWav(Uint8List wav) async {
    clips.add(Uint8List.fromList(wav));
  }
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
