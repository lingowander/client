// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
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

  test('unknown or corrupt blobs parse as no save', () {
    expect(parseCafeOpeningSave(''), isNull);
    expect(parseCafeOpeningSave('not json'), isNull);
    expect(parseCafeOpeningSave('[]'), isNull);
    expect(parseCafeOpeningSave('{"version": 99}'), isNull);
    expect(
      parseCafeOpeningSave(
        jsonEncode({
          'version': 1,
          'scene_id': 's_0042',
          'seed': 1,
          'beat_index': 0,
          'resolved': false,
          'player_inputs': <String>[],
          'beats': <Object>[],
        }),
      ),
      isNull,
    );
  });

  test(
    'file store reads a temp directory and ignores a corrupt file',
    () async {
      final temp = Directory.systemTemp.createTempSync('lingo-cafe-save');
      addTearDown(() {
        if (temp.existsSync()) temp.deleteSync(recursive: true);
      });
      final store = FileCafeSaveStore(directory: () async => temp);
      expect(await store.load(), isNull);

      File('${temp.path}${Platform.pathSeparator}$cafeSaveFileName')
          .writeAsStringSync('{broken');
      expect(await store.load(), isNull);

      File('${temp.path}${Platform.pathSeparator}$cafeSaveFileName')
          .writeAsStringSync(jsonEncode({'version': 2, 'scene_id': 's_0042'}));
      expect(await store.load(), isNull);
    },
  );

  testWidgets('advancing then rebuilding restores the last cafe beat', (
    tester,
  ) async {
    final store = MemoryCafeSaveStore();
    await _open(tester, store);
    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);

    await _reopen(tester, store);
    expect(find.textContaining('Do you want anything else'), findsOneWidget);
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('cafe-done')), findsNothing);
    expect(find.byKey(const Key('cafe-choice-c1')), findsOneWidget);
    expect(find.text('建议：选字。打字、选字、按住说话都可以。'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Iced latte, no sugar'));
  });

  testWidgets('a finished scene stays on the closing page after rebuild', (
    tester,
  ) async {
    final store = MemoryCafeSaveStore();
    await _open(tester, store);
    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Do you want anything else'));
    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Iced latte, no sugar'));
    await _type(tester, 'Thanks.');
    await _until(tester, find.byKey(const Key('cafe-done')));

    await _reopen(tester, store);
    expect(find.byKey(const Key('cafe-done')), findsOneWidget);
    expect(find.text('这一场到这里。'), findsOneWidget);
    expect(find.text('再开一局'), findsOneWidget);
    expect(find.byKey(const Key('cafe-field')), findsNothing);
    expect(find.textContaining('keep the window seat for you'), findsOneWidget);
    expect(find.textContaining('你：Thanks.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('cafe-restart')));
    await tester.tap(find.byKey(const Key('cafe-restart')));
    await _until(
      tester,
      find.textContaining('Morning. The window seat is free'),
    );
    expect(find.byKey(const Key('cafe-done')), findsNothing);
    expect(find.textContaining('你：Thanks.'), findsNothing);
  });

  testWidgets('a corrupt save starts the opening and does not crash', (
    tester,
  ) async {
    final store = MemoryCafeSaveStore()..raw = '{this is not a save';
    await _open(tester, store);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('cafe-error')), findsNothing);
    expect(find.textContaining('Do you want anything else'), findsNothing);
  });

  testWidgets('an unknown save version starts the opening and does not crash', (
    tester,
  ) async {
    final store = MemoryCafeSaveStore()
      ..raw = jsonEncode({
        'version': 99,
        'scene_id': 's_0042',
        'seed': 1,
        'beat_index': 1,
        'resolved': false,
        'player_inputs': ['An iced latte, please.'],
        'beats': <Object>[],
      });
    await _open(tester, store);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('cafe-error')), findsNothing);
    expect(find.textContaining('你：An iced latte, please.'), findsNothing);
  });

  test('a file save round-trips through an injected temp directory', () async {
    final temp = Directory.systemTemp.createTempSync('lingo-cafe-resume');
    addTearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    final store = FileCafeSaveStore(directory: () async => temp);
    const save = CafeOpeningSave(
      version: cafeSaveVersion,
      sceneId: 's_0042',
      seed: 1,
      beatIndex: 1,
      resolved: false,
      playerInputs: ['An iced latte, please.'],
      beats: [
        CafeSaveBeat(
          playerInput: '',
          resolved: false,
          lines: [
            CafeSaveLine(
              expression: 'smile',
              text: 'Morning. The window seat is free, if you want it.',
            ),
          ],
        ),
        CafeSaveBeat(
          playerInput: 'An iced latte, please.',
          resolved: false,
          lines: [
            CafeSaveLine(
              expression: 'smile',
              text: 'An iced latte. Do you want anything else with it?',
            ),
          ],
        ),
      ],
    );
    await store.save(save);
    final loaded = await store.load();
    expect(loaded, isNotNull);
    expect(loaded!.version, cafeSaveVersion);
    expect(loaded.beatIndex, 1);
    expect(loaded.playerInputs, ['An iced latte, please.']);
    expect(
      loaded.beats.last.lines.single.text,
      contains('Do you want anything else'),
    );

    final file = File('${temp.path}${Platform.pathSeparator}$cafeSaveFileName');
    final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(decoded['version'], cafeSaveVersion);
  });
}

Future<void> _open(WidgetTester tester, CafeSaveStore store) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(LingowanderApp(key: UniqueKey(), saveStore: store));
  await _until(tester, find.byKey(const Key('skeleton-confirm')));
  await tester.tap(find.byKey(const Key('skeleton-confirm')));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
}

Future<void> _reopen(WidgetTester tester, CafeSaveStore store) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(LingowanderApp(key: UniqueKey(), saveStore: store));
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(const Key('cafe-dialogue')).evaluate().isNotEmpty) return;
  }
  fail('重建后没有回到咖馆对白');
}

Future<void> _type(WidgetTester tester, String text) async {
  final field = find.byKey(const Key('cafe-field'));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  final send = find.byKey(const Key('cafe-send'));
  await tester.ensureVisible(send);
  await tester.tap(send);
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('未出现 $finder');
}
