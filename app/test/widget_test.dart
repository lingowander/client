// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The asset bundle caches the Future from the first test. A later test's
  // fake-async zone never resumes that already-completed Future, so the
  // opening stays on "正在开场…". Clearing the cache makes each test load again.
  setUp(rootBundle.clear);

  testWidgets('word choice then typing finishes the cafe opening', (
    tester,
  ) async {
    await _open(tester);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.text('建议：选字。打字、选字、按住说话都可以。'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Iced latte, no sugar'));
    expect(
      find.textContaining('The poster by the door is gone'),
      findsOneWidget,
    );
    expect(find.text('建议：打字。打字、选字、按住说话都可以。'), findsOneWidget);
    expect(find.byKey(const Key('cafe-choice-c1')), findsNothing);

    await tester.enterText(find.byKey(const Key('cafe-field')), 'Thanks.');
    await tester.tap(find.byKey(const Key('cafe-send')));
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

  testWidgets('mock hold-to-talk submits a transcript and advances', (
    tester,
  ) async {
    await _open(tester);
    final voice = find.byKey(const Key('cafe-voice'));
    final gesture = await tester.startGesture(tester.getCenter(voice));
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.up();
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(find.textContaining('mock 识别'), findsOneWidget);
    expect(find.byKey(const Key('cafe-voice-status')), findsOneWidget);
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

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  // A fresh key so each test mounts a new session. pumpWidget reuses State
  // when the root widget type and key stay the same.
  await tester.pumpWidget(LingowanderApp(key: UniqueKey()));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('cafe-field')), text);
  await tester.tap(find.byKey(const Key('cafe-send')));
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
