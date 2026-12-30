// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/save_sync/cafe_save.dart';
import 'package:lingowander/features/story/opening_skeleton_page.dart';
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

  testWidgets('launch shows the mock default protagonist card', (tester) async {
    await _pumpApp(tester);

    expect(find.byKey(const Key('skeleton-card')), findsOneWidget);
    expect(find.text('默认主角卡'), findsOneWidget);
    expect(find.byKey(const Key('skeleton-mock')), findsOneWidget);
    expect(find.text('mock'), findsOneWidget);
    expect(find.text('这是 mock 默认骨架，不是模型生成。'), findsOneWidget);
    expect(find.text('身份'), findsOneWidget);
    expect(find.text(kMockSkeletonIdentity), findsOneWidget);
    expect(find.text('动机'), findsOneWidget);
    expect(find.text(kMockSkeletonMotive), findsOneWidget);
    expect(find.byKey(const Key('skeleton-confirm')), findsOneWidget);
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsNothing,
    );
    expect(find.byKey(const Key('cafe-place')), findsNothing);
  });

  testWidgets('confirming the default card enters the cafe opening', (
    tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.byKey(const Key('skeleton-confirm')));
    await _until(
      tester,
      find.textContaining('Morning. The window seat is free'),
    );

    expect(find.byKey(const Key('skeleton-card')), findsNothing);
    expect(find.byKey(const Key('cafe-place')), findsOneWidget);
    expect(find.text('星猫咖馆'), findsOneWidget);
    expect(find.text('建议：选字。打字、选字、按住说话都可以。'), findsOneWidget);
  });

  testWidgets('the cafe opening starts with nothing filled in', (tester) async {
    await _pumpApp(tester);

    expect(find.byType(TextField), findsNothing);
    expect(find.text('不填也可以开始。'), findsOneWidget);
    await tester.tap(find.byKey(const Key('skeleton-confirm')));
    await _until(
      tester,
      find.textContaining('Morning. The window seat is free'),
    );

    expect(find.byKey(const Key('cafe-field')), findsOneWidget);
    expect(find.byKey(const Key('cafe-choice-c1')), findsOneWidget);
  });
}

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    LingowanderApp(key: UniqueKey(), saveStore: MemoryCafeSaveStore()),
  );
  await _until(tester, find.byKey(const Key('skeleton-confirm')));
}

Future<void> _until(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('未出现 $finder');
}
