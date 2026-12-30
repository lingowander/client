// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
import 'package:lingowander/features/story/cafe_memoir.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

const _l1 = 'Morning. The window seat is free, if you want it.';
const _l2 = 'I can take your order whenever you are ready.';
const _order = 'An iced latte, please.';
const _latte = 'An iced latte. Do you want anything else with it?';
const _noSugar = 'No sugar, please.';
const _remembered = 'Iced latte, no sugar. I will remember that.';
const _poster = 'The poster by the door is gone. It was there yesterday.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });

  test('memoir entries freeze original language and text at write time', () {
    final log = CafeMemoirLog();
    log.recordBeat(
      momentId: 'b0',
      originalLang: 'en',
      playerInput: '',
      lineTexts: [_l1],
    );
    log.recordBeat(
      momentId: 'b1',
      originalLang: 'zh',
      playerInput: _order,
      lineTexts: [_latte],
    );

    expect(log.entries, hasLength(3));
    expect(log.entries[0].originalLang, 'en');
    expect(log.entries[0].originalText, _l1);
    expect(log.entries[1].originalLang, 'zh');
    expect(log.entries[1].originalText, _order);
    expect(log.entries[2].originalLang, 'zh');
    expect(log.entries[2].displayText, 'Mika：$_latte');
  });

  test(
    'displayed text language ignores a tag that does not change the text',
    () {
      expect(cafeDisplayedOriginalLang(_remembered, declaredLang: 'en'), 'en');
      expect(cafeDisplayedOriginalLang(_remembered, fallbackLang: 'zh'), 'en');
      expect(cafeDisplayedOriginalLang('冰拿铁，不加糖。', fallbackLang: 'en'), 'zh');
      expect(cafeDisplayedOriginalLang('冰拿铁，不加糖。', declaredLang: 'zh'), 'zh');
    },
  );

  testWidgets(
    'memoir lists shown dialogue and player input in order with language',
    (tester) async {
      await _open(tester);
      await _advanceOpening(tester);
      await _openMemoir(tester);

      const expected = <(String, String)>[
        ('Mika：$_l1', 'en'),
        ('Mika：$_l2', 'en'),
        ('你：$_order', 'en'),
        ('Mika：$_latte', 'en'),
        ('你：$_noSugar', 'en'),
        ('Mika：$_remembered', 'en'),
        ('Mika：$_poster', 'en'),
      ];
      expect(_memoirTexts(tester), [for (final item in expected) item.$1]);
      expect(_memoirLangs(tester), [for (final item in expected) item.$2]);

      for (final item in expected) {
        expect(find.text(item.$1), findsWidgets);
      }
    },
  );

  testWidgets(
    'memoir original_lang matches the language of the displayed text',
    (tester) async {
      await _open(tester);
      await _advanceOpening(tester);

      expect(find.textContaining(_remembered), findsOneWidget);
      expect(find.textContaining('冰拿铁'), findsNothing);

      await _openMemoir(tester);
      expect(_memoirTexts(tester), contains('Mika：$_remembered'));
      expect(_memoirLangs(tester), everyElement('en'));
      for (final lang in _memoirLangs(tester)) {
        expect(lang, 'en');
      }
    },
  );

  testWidgets(
    'changing a language tag does not rewrite old entries or retag English text',
    (tester) async {
      final language = CafeCurrentLanguage('en');
      await _open(tester, language: language);
      await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
      await tester.tap(find.byKey(const Key('cafe-choice-c1')));
      await _until(tester, find.textContaining('Do you want anything else'));

      await _openMemoir(tester);
      final oldTexts = _memoirTexts(tester);
      final oldLangs = _memoirLangs(tester);
      expect(oldTexts, ['Mika：$_l1', 'Mika：$_l2', '你：$_order', 'Mika：$_latte']);
      expect(oldLangs, everyElement('en'));
      await _closeMemoir(tester);

      language.code = 'zh';
      await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
      await tester.tap(find.byKey(const Key('cafe-choice-c1')));
      await _until(tester, find.textContaining('Iced latte, no sugar'));

      expect(find.textContaining(_remembered), findsOneWidget);
      expect(find.textContaining('冰拿铁'), findsNothing);

      await _openMemoir(tester);
      expect(_memoirTexts(tester).take(oldTexts.length), oldTexts);
      expect(_memoirLangs(tester).take(oldLangs.length), oldLangs);
      expect(_memoirTexts(tester).skip(oldTexts.length), [
        '你：$_noSugar',
        'Mika：$_remembered',
        'Mika：$_poster',
      ]);
      // The tag mutation did not change the shown dialogue, so new entries
      // keep the language of the English text that was actually displayed.
      expect(_memoirLangs(tester).skip(oldLangs.length), everyElement('en'));
      expect(_memoirLangs(tester), everyElement('en'));
    },
  );

  testWidgets(
    'restored progress rebuilds memoir once from redisplayed dialogue',
    (tester) async {
      final store = MemoryCafeSaveStore();
      await _open(tester, store: store);
      await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
      await tester.tap(find.byKey(const Key('cafe-choice-c1')));
      await _until(tester, find.textContaining('Do you want anything else'));

      await _reopen(tester, store);
      await _openMemoir(tester);
      expect(_memoirTexts(tester), [
        'Mika：$_l1',
        'Mika：$_l2',
        '你：$_order',
        'Mika：$_latte',
      ]);
      expect(_memoirLangs(tester), everyElement('en'));
      expect(find.text('你：$_order'), findsWidgets);
    },
  );

  testWidgets('memoir control stays off existing cafe chrome', (tester) async {
    await _open(tester);
    final memoir = tester.getRect(find.byKey(const Key('cafe-memoir')));
    final place = tester.getRect(find.byKey(const Key('cafe-place')));
    final visuals = tester.getRect(
      find.byKey(const Key('cafe-visuals-toggle')),
    );
    final translation = tester.getRect(
      find.byKey(const Key('cafe-translation-mode')),
    );
    final dialogue = tester.getRect(find.byKey(const Key('cafe-dialogue')));
    expect(memoir.overlaps(place), isFalse);
    expect(memoir.overlaps(visuals), isFalse);
    expect(memoir.overlaps(translation), isFalse);
    expect(memoir.overlaps(dialogue), isFalse);
    expect(memoir.top, greaterThan(place.bottom));
  });
}

Future<void> _open(
  WidgetTester tester, {
  CafeSaveStore? store,
  CafeCurrentLanguage? language,
}) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    LingowanderApp(
      key: UniqueKey(),
      saveStore: store ?? MemoryCafeSaveStore(),
      language: language,
    ),
  );
  await _confirmDefaultCardIfShown(tester);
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

Future<void> _confirmDefaultCardIfShown(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.byKey(const Key('cafe-dialogue')).evaluate().isNotEmpty) return;
    final confirm = find.byKey(const Key('skeleton-confirm'));
    if (confirm.evaluate().isNotEmpty) {
      await tester.tap(confirm);
      await tester.pump();
      return;
    }
  }
  fail('启动后既没有默认主角卡，也没有咖馆对白');
}

Future<void> _advanceOpening(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
  await tester.tap(find.byKey(const Key('cafe-choice-c1')));
  await _until(tester, find.textContaining('Do you want anything else'));
  await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
  await tester.tap(find.byKey(const Key('cafe-choice-c1')));
  await _until(tester, find.textContaining('Iced latte, no sugar'));
}

Future<void> _openMemoir(WidgetTester tester) async {
  final button = find.byKey(const Key('cafe-memoir'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pump();
  expect(find.byKey(const Key('cafe-memoir-panel')), findsOneWidget);
}

Future<void> _closeMemoir(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('cafe-memoir-close')));
  await tester.pump();
  expect(find.byKey(const Key('cafe-memoir-panel')), findsNothing);
}

List<String> _memoirTexts(WidgetTester tester) {
  final texts = <String>[];
  for (var i = 0; ; i++) {
    final finder = find.byKey(Key('cafe-memoir-text-$i'));
    if (finder.evaluate().isEmpty) break;
    texts.add(tester.widget<Text>(finder).data!);
  }
  return texts;
}

List<String> _memoirLangs(WidgetTester tester) {
  final langs = <String>[];
  for (var i = 0; ; i++) {
    final finder = find.byKey(Key('cafe-memoir-lang-$i'));
    if (finder.evaluate().isEmpty) break;
    langs.add(tester.widget<Text>(finder).data!);
  }
  return langs;
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('未出现 $finder');
}
