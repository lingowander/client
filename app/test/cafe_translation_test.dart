// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
import 'package:lingowander/main.dart';
import 'package:material_ui/material_ui.dart';

const _l1Original = 'Morning. The window seat is free, if you want it.';
const _l1Translation = '早。靠窗的位子空着，你要是想坐就坐。';
const _l2Original = 'I can take your order whenever you are ready.';
const _l1Key = Key('cafe-line-0-0-l1');
const _l2Key = Key('cafe-line-0-1-l2');
const _l1TranslationKey = Key('cafe-line-translation-0-0-l1');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          return null;
        });
  });

  testWidgets('default translation mode is hold and hides existing copy', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byKey(const Key('cafe-translation-mode')), findsOneWidget);
    expect(find.byKey(const Key('cafe-translation-hold')), findsOneWidget);
    expect(find.text('Mika：$_l1Original'), findsOneWidget);
    expect(find.text('Mika：$_l2Original'), findsOneWidget);
    expect(find.text(_l1Translation), findsNothing);
    expect(find.byKey(_l1TranslationKey), findsNothing);
  });

  testWidgets('always shows translation under a line that has one', (
    tester,
  ) async {
    await _open(tester);
    await _chooseMode(tester, const Key('cafe-translation-always'));

    expect(find.text('Mika：$_l1Original'), findsOneWidget);
    expect(find.text(_l1Translation), findsOneWidget);
    expect(find.byKey(_l1TranslationKey), findsOneWidget);

    final original = tester.getRect(find.text('Mika：$_l1Original'));
    final translated = tester.getRect(find.byKey(_l1TranslationKey));
    expect(translated.top, greaterThanOrEqualTo(original.bottom - 0.5));

    expect(find.text('Mika：$_l2Original'), findsOneWidget);
    expect(find.byKey(const Key('cafe-line-translation-0-1-l2')), findsNothing);
  });

  testWidgets('off hides translation even after a long press', (tester) async {
    await _open(tester);
    await _chooseMode(tester, const Key('cafe-translation-off'));
    expect(find.text(_l1Translation), findsNothing);

    await tester.ensureVisible(find.byKey(_l1Key));
    await tester.longPress(find.byKey(_l1Key));
    await tester.pump();
    expect(find.text(_l1Translation), findsNothing);
    expect(find.byKey(_l1TranslationKey), findsNothing);
    expect(find.text('Mika：$_l2Original'), findsOneWidget);
  });

  testWidgets('hold shows one line while pressed and hides it on release', (
    tester,
  ) async {
    await _open(tester);
    expect(find.text(_l1Translation), findsNothing);

    await tester.ensureVisible(find.byKey(_l1Key));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_l1Key)),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    expect(find.text(_l1Translation), findsOneWidget);
    expect(find.byKey(_l1TranslationKey), findsOneWidget);
    expect(find.text('Mika：$_l2Original'), findsOneWidget);
    expect(find.byKey(const Key('cafe-line-translation-0-1-l2')), findsNothing);

    await gesture.up();
    await tester.pump();
    expect(find.text(_l1Translation), findsNothing);
    expect(find.byKey(_l1TranslationKey), findsNothing);
  });

  testWidgets('hold on a line without translation does not invent one', (
    tester,
  ) async {
    await _open(tester);
    await tester.ensureVisible(find.byKey(_l2Key));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(_l2Key)),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    expect(find.text('Mika：$_l2Original'), findsOneWidget);
    expect(find.text(_l1Translation), findsNothing);
    expect(find.byKey(const Key('cafe-line-translation-0-1-l2')), findsNothing);
    await gesture.up();
    await tester.pump();
    expect(find.byKey(const Key('cafe-line-translation-0-1-l2')), findsNothing);
  });

  testWidgets('the mode control stays off the dialogue panel', (tester) async {
    await _open(tester);
    final control = tester.getRect(
      find.byKey(const Key('cafe-translation-mode')),
    );
    final dialogue = tester.getRect(find.byKey(const Key('cafe-dialogue')));
    final place = tester.getRect(find.byKey(const Key('cafe-place')));
    expect(control.overlaps(dialogue), isFalse);
    expect(control.overlaps(place), isFalse);
    expect(control.top, lessThan(dialogue.top));
  });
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

Future<void> _chooseMode(WidgetTester tester, Key key) async {
  final chip = find.byKey(key);
  await tester.ensureVisible(chip);
  await tester.tap(chip);
  await tester.pump();
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('未出现 $finder');
}
