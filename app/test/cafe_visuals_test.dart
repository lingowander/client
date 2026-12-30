// SPDX-License-Identifier: GPL-3.0-only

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

  testWidgets('closing the picture hides the background and the sprite', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byKey(const Key('cafe-background')), findsOneWidget);
    expect(find.byKey(const Key('cafe-sprite')), findsOneWidget);
    expect(find.text('关闭画面'), findsOneWidget);

    await _toggleVisuals(tester);

    expect(find.byKey(const Key('cafe-background')), findsNothing);
    expect(find.byKey(const Key('cafe-sprite')), findsNothing);
    expect(find.text('打开画面'), findsOneWidget);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('cafe-dialogue')), findsOneWidget);
    expect(find.byKey(const Key('cafe-choice-c1')), findsOneWidget);
    expect(find.byKey(const Key('cafe-field')), findsOneWidget);
    expect(find.byKey(const Key('cafe-voice')), findsOneWidget);
  });

  testWidgets('word choice still advances after the picture is closed', (
    tester,
  ) async {
    await _open(tester);
    await _toggleVisuals(tester);

    await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
    await tester.tap(find.byKey(const Key('cafe-choice-c1')));
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(find.byKey(const Key('cafe-background')), findsNothing);
    expect(find.byKey(const Key('cafe-sprite')), findsNothing);
  });

  testWidgets('typing still advances after the picture is closed', (
    tester,
  ) async {
    await _open(tester);
    await _toggleVisuals(tester);

    await _type(tester, '1');
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);

    await _type(tester, 'No sugar, please.');
    await _until(tester, find.textContaining('Iced latte, no sugar'));
    expect(find.byKey(const Key('cafe-background')), findsNothing);
    expect(find.byKey(const Key('cafe-sprite')), findsNothing);
    expect(find.byKey(const Key('cafe-field')), findsOneWidget);
  });

  testWidgets('mock hold-to-talk still advances after the picture is closed', (
    tester,
  ) async {
    await _open(tester);
    await _toggleVisuals(tester);

    final voice = find.byKey(const Key('cafe-voice'));
    await tester.ensureVisible(voice);
    final gesture = await tester.startGesture(tester.getCenter(voice));
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.up();
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('cafe-field')))
          .controller!
          .text,
      'An iced latte, please.',
    );
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.textContaining('Do you want anything else'), findsNothing);
    expect(find.textContaining('你：'), findsNothing);

    final send = find.byKey(const Key('cafe-send'));
    await tester.ensureVisible(send);
    await tester.tap(send);
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(find.textContaining('mock 识别'), findsOneWidget);
    expect(find.byKey(const Key('cafe-background')), findsNothing);
    expect(find.byKey(const Key('cafe-sprite')), findsNothing);
  });

  testWidgets('reopening the picture restores the background and the sprite', (
    tester,
  ) async {
    await _open(tester);
    await _toggleVisuals(tester);
    expect(find.byKey(const Key('cafe-background')), findsNothing);
    expect(find.byKey(const Key('cafe-sprite')), findsNothing);

    await _toggleVisuals(tester);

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
    expect(find.text('关闭画面'), findsOneWidget);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
  });

  testWidgets(
    'the close control stays on the left and leaves the top-right free',
    (tester) async {
      await _open(tester);
      final toggle = tester.getRect(
        find.byKey(const Key('cafe-visuals-toggle')),
      );
      final place = tester.getRect(find.byKey(const Key('cafe-place')));
      final view = tester.view.physicalSize / tester.view.devicePixelRatio;

      expect(toggle.left, greaterThanOrEqualTo(place.right));
      expect(toggle.center.dx, lessThan(view.width / 2));
      expect(toggle.right, lessThan(view.width * 0.6));
      expect(toggle.overlaps(place), isFalse);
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
  await _until(tester, find.byKey(const Key('skeleton-confirm')));
  await tester.tap(find.byKey(const Key('skeleton-confirm')));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
}

Future<void> _toggleVisuals(WidgetTester tester) async {
  final toggle = find.byKey(const Key('cafe-visuals-toggle'));
  await tester.ensureVisible(toggle);
  await tester.tap(toggle);
  await tester.pump();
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
