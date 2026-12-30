// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

const _openingEn = 'Morning. The window seat is free';
const _nextEn = 'Do you want anything else';
const _rememberedEn = 'Iced latte, no sugar';
const _closingEn = 'keep the window seat for you';
const _nextZh = 'mock：冰拿铁。还要别的吗？';
const _openingZh = 'mock：早上好。靠窗的位子空着';
const _nextZhPure = 'mock 纯游戏：冰拿铁。还要别的吗？';
const _openingZhPure = 'mock 纯游戏：早上好。靠窗的位子空着';
const _nextEnPure = 'mock: An iced latte. Do you want anything else with it?';
const _openingEnPure = 'mock: Morning. The window seat is free';
const _rememberedZh = 'mock：冰拿铁，不加糖';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });

  testWidgets(
    'cafe play can open settings with four paths and default next line',
    (tester) async {
      await _open(tester);
      expect(find.byKey(const Key('cafe-settings')), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);

      final settings = tester.getRect(find.byKey(const Key('cafe-settings')));
      final translation = tester.getRect(
        find.byKey(const Key('cafe-translation-mode')),
      );
      final place = tester.getRect(find.byKey(const Key('cafe-place')));
      expect(settings.overlaps(translation), isFalse);
      expect(settings.overlaps(place), isFalse);

      await _openSettings(tester);
      expect(find.byKey(const Key('settings-page')), findsOneWidget);
      expect(find.text('● 中文→英语'), findsOneWidget);
      expect(find.text('○ 英语→中文'), findsOneWidget);
      expect(find.text('○ 中文＝中文（纯游戏）'), findsOneWidget);
      expect(find.text('○ 英语＝英语（纯游戏）'), findsOneWidget);
      expect(find.byKey(const Key('settings-pair-zh-en')), findsOneWidget);
      expect(find.byKey(const Key('settings-pair-en-zh')), findsOneWidget);
      expect(find.byKey(const Key('settings-pair-zh-zh')), findsOneWidget);
      expect(find.byKey(const Key('settings-pair-en-en')), findsOneWidget);
      expect(find.text('● 下一句'), findsOneWidget);
      expect(find.text('○ 下一场'), findsOneWidget);
    },
  );

  testWidgets(
    'default next line keeps shown dialogue and switches after the next submit',
    (tester) async {
      await _open(tester);
      await _openSettings(tester);
      await _tapKey(tester, const Key('settings-pair-en-zh'));
      await _tapKey(tester, const Key('settings-close'));

      expect(find.textContaining(_openingEn), findsOneWidget);
      expect(find.textContaining(_openingZh), findsNothing);
      expect(find.text('An iced latte, please.'), findsOneWidget);

      await _tapKey(tester, const Key('cafe-choice-c1'));
      await _waitIdle(tester);
      await _until(tester, find.textContaining(_nextZh));
      expect(find.textContaining(_openingEn), findsOneWidget);
      expect(find.textContaining(_nextEn), findsNothing);
      expect(find.text('mock：不要糖。'), findsOneWidget);
    },
  );

  testWidgets('next scene keeps the current scene and switches after 再开一局', (
    tester,
  ) async {
    await _open(tester);
    await _openSettings(tester);
    await _tapKey(tester, const Key('settings-effective-next-scene'));
    await _tapKey(tester, const Key('settings-pair-en-zh'));
    expect(find.text('● 下一场'), findsOneWidget);
    await _tapKey(tester, const Key('settings-close'));

    expect(find.textContaining(_openingEn), findsOneWidget);

    await _tapKey(tester, const Key('cafe-choice-c1'));
    await _waitIdle(tester);
    await _until(tester, find.textContaining(_nextEn));
    expect(find.textContaining(_nextZh), findsNothing);

    await _tapKey(tester, const Key('cafe-choice-c1'));
    await _waitIdle(tester);
    await _until(tester, find.textContaining(_rememberedEn));
    expect(find.textContaining('mock：冰拿铁，不加糖'), findsNothing);

    await _type(tester, 'Thanks.');
    await _until(tester, find.byKey(const Key('cafe-done')));
    expect(find.textContaining(_closingEn), findsOneWidget);
    expect(find.text('这一场到这里。'), findsOneWidget);

    await _tapKey(tester, const Key('cafe-restart'));
    await _until(tester, find.textContaining(_openingZh));
    expect(find.textContaining(_openingEn), findsNothing);
    expect(find.text('mock：请给我一杯冰拿铁。'), findsOneWidget);
  });

  testWidgets('each of the four launch paths can be selected', (tester) async {
    await _open(tester);

    await _choosePairAndSubmit(tester, 'zh-en');
    await _until(tester, find.textContaining(_nextEn));
    expect(find.textContaining(_nextZh), findsNothing);

    await _restartToOpening(tester, _openingEn);
    await _choosePairAndSubmit(tester, 'en-zh');
    await _until(tester, find.textContaining(_nextZh));

    await _restartAfterSwitch(tester, 'en-zh', _openingZh);
    await _choosePairAndSubmit(tester, 'zh-zh');
    await _until(tester, find.textContaining(_nextZhPure));

    await _restartAfterSwitch(tester, 'zh-zh', _openingZhPure);
    await _choosePairAndSubmit(tester, 'en-en');
    await _until(tester, find.textContaining(_nextEnPure));
    expect(find.textContaining(_openingZhPure), findsOneWidget);
    expect(find.textContaining(_openingEnPure), findsNothing);
  });

  testWidgets(
    'switching later in the same scene keeps shown dialogue and applies on the next submit',
    (tester) async {
      await _open(tester);
      await _tapKey(tester, const Key('cafe-choice-c1'));
      await _waitIdle(tester);
      await _until(tester, find.textContaining(_nextEn));

      await _openSettings(tester);
      await _tapKey(tester, const Key('settings-pair-en-zh'));
      await _tapKey(tester, const Key('settings-close'));

      expect(find.textContaining(_openingEn), findsOneWidget);
      expect(find.textContaining(_nextEn), findsOneWidget);
      expect(find.textContaining(_nextZh), findsNothing);
      expect(find.text('No sugar, please.'), findsOneWidget);

      await _tapKey(tester, const Key('cafe-choice-c1'));
      await _waitIdle(tester);
      await _until(tester, find.textContaining(_rememberedZh));
      expect(find.textContaining(_openingEn), findsOneWidget);
      expect(find.textContaining(_nextEn), findsOneWidget);
      expect(find.textContaining(_rememberedEn), findsNothing);
    },
  );

  testWidgets(
    'switching after 这一场到这里 keeps shown dialogue and applies on 再开一局',
    (tester) async {
      await _open(tester);
      await _finishScene(tester);
      expect(find.text('这一场到这里。'), findsOneWidget);
      expect(find.byKey(const Key('cafe-settings')), findsOneWidget);
      expect(find.textContaining(_closingEn), findsOneWidget);

      await _openSettings(tester);
      await _tapKey(tester, const Key('settings-pair-en-zh'));
      await _tapKey(tester, const Key('settings-close'));

      expect(find.textContaining(_openingEn), findsOneWidget);
      expect(find.textContaining(_closingEn), findsOneWidget);
      expect(find.textContaining(_openingZh), findsNothing);
      expect(find.text('这一场到这里。'), findsOneWidget);

      await _tapKey(tester, const Key('cafe-restart'));
      await _until(tester, find.textContaining(_openingZh));
      expect(find.textContaining(_openingEn), findsNothing);
      expect(find.text('mock：请给我一杯冰拿铁。'), findsOneWidget);
    },
  );
}

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    LingowanderApp(key: UniqueKey(), saveStore: MemoryCafeSaveStore()),
  );
  await _confirmIfCardShown(tester);
  await _until(tester, find.textContaining(_openingEn));
}

Future<void> _confirmIfCardShown(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(const Key('skeleton-confirm')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('skeleton-confirm')));
      await tester.pump();
      return;
    }
    if (find.textContaining(_openingEn).evaluate().isNotEmpty) return;
    if (find.byKey(const Key('cafe-dialogue')).evaluate().isNotEmpty) return;
  }
  fail('启动后既没有默认主角卡，也没有进入咖馆');
}

Future<void> _openSettings(WidgetTester tester) async {
  await _tapKey(tester, const Key('cafe-settings'));
  await _until(tester, find.byKey(const Key('settings-page')));
}

Future<void> _choosePairAndSubmit(WidgetTester tester, String pairKey) async {
  await _openSettings(tester);
  await _tapKey(tester, Key('settings-pair-$pairKey'));
  expect(find.byKey(Key('settings-pair-$pairKey')), findsOneWidget);
  await _tapKey(tester, const Key('settings-close'));
  await _tapKey(tester, const Key('cafe-choice-c1'));
  await _waitIdle(tester);
}

Future<void> _restartToOpening(WidgetTester tester, String opening) async {
  await _finishScene(tester);
  await _tapKey(tester, const Key('cafe-restart'));
  await _until(tester, find.textContaining(opening));
}

Future<void> _restartAfterSwitch(
  WidgetTester tester,
  String pairKey,
  String opening,
) async {
  await _openSettings(tester);
  await _tapKey(tester, const Key('settings-effective-next-scene'));
  await _tapKey(tester, Key('settings-pair-$pairKey'));
  await _tapKey(tester, const Key('settings-close'));
  await _finishScene(tester);
  await _tapKey(tester, const Key('cafe-restart'));
  await _until(tester, find.textContaining(opening));
  await _openSettings(tester);
  await _tapKey(tester, const Key('settings-effective-next-line'));
  await _tapKey(tester, const Key('settings-close'));
}

Future<void> _finishScene(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    if (find.byKey(const Key('cafe-done')).evaluate().isNotEmpty) break;
    if (find.byKey(const Key('cafe-choice-c1')).evaluate().isNotEmpty) {
      await _tapKey(tester, const Key('cafe-choice-c1'));
      await _waitIdle(tester);
      continue;
    }
    if (find.byKey(const Key('cafe-field')).evaluate().isNotEmpty) {
      await _type(tester, 'Thanks.');
      await _until(tester, find.byKey(const Key('cafe-done')));
      break;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  await _until(tester, find.byKey(const Key('cafe-done')));
}

Future<void> _waitIdle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(const Key('cafe-done')).evaluate().isNotEmpty) return;
    final field = find.byKey(const Key('cafe-field'));
    if (field.evaluate().isEmpty) continue;
    if (tester.widget<TextField>(field).enabled ?? false) return;
  }
  fail('回合没有结束忙碌状态');
}

Future<void> _tapKey(WidgetTester tester, Key key) async {
  final finder = find.byKey(key);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _type(WidgetTester tester, String text) async {
  final field = find.byKey(const Key('cafe-field'));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await _tapKey(tester, const Key('cafe-send'));
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('未出现 $finder');
}
