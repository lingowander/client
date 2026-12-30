// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lingowander/features/input/mock_mic_permission.dart';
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

  testWidgets('default launch keeps mock hold-to-talk available', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byKey(const Key('cafe-mic-denied')), findsNothing);
    expect(find.text(kMockMicDeniedNote), findsNothing);
    expect(find.text('按住说话（mock）'), findsOneWidget);
    expect(
      find.text('语音不使用麦克风，也不做识别。松开后把 mock 文本填进输入框，改完再发送。'),
      findsOneWidget,
    );

    final voice = tester.widget<Listener>(find.byKey(const Key('cafe-voice')));
    expect(voice.onPointerDown, isNotNull);
    expect(voice.onPointerUp, isNotNull);

    await _holdTalk(tester);
    expect(_fieldText(tester), 'An iced latte, please.');
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.textContaining('Do you want anything else'), findsNothing);
    expect(find.textContaining('你：'), findsNothing);
    expect(find.textContaining('mock 识别'), findsOneWidget);

    await _send(tester);
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(find.textContaining('mock 识别'), findsOneWidget);
  });

  testWidgets('injected denied permission disables hold-to-talk and explains', (
    tester,
  ) async {
    await _open(tester, micPermission: const MockMicPermission.denied());

    expect(find.byKey(const Key('cafe-mic-denied')), findsOneWidget);
    expect(find.text(kMockMicDeniedNote), findsOneWidget);
    expect(find.text('按住说话（已停用）'), findsOneWidget);
    expect(find.text('按住说话（mock）'), findsNothing);
    expect(find.byKey(const Key('cafe-voice-note')), findsNothing);

    final voice = tester.widget<Listener>(find.byKey(const Key('cafe-voice')));
    expect(voice.onPointerDown, isNull);
    expect(voice.onPointerUp, isNull);
    expect(voice.onPointerCancel, isNull);

    await _holdTalk(tester);
    await tester.pump(const Duration(milliseconds: 80));
    expect(
      find.textContaining('Morning. The window seat is free'),
      findsOneWidget,
    );
    expect(find.textContaining('Do you want anything else'), findsNothing);
    expect(find.textContaining('你：'), findsNothing);
    expect(find.textContaining('录音中'), findsNothing);
    expect(find.textContaining('mock 识别'), findsNothing);
    expect(find.byKey(const Key('cafe-voice-status')), findsNothing);
  });

  testWidgets('typing still advances when microphone permission is denied', (
    tester,
  ) async {
    await _open(tester, micPermission: const MockMicPermission.denied());

    final field = tester.widget<TextField>(find.byKey(const Key('cafe-field')));
    expect(field.enabled, isTrue);
    final send = tester.widget<FilledButton>(
      find.byKey(const Key('cafe-send')),
    );
    expect(send.onPressed, isNotNull);

    await _type(tester, '1');
    await _until(tester, find.textContaining('Do you want anything else'));
    expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
    expect(find.byKey(const Key('cafe-mic-denied')), findsOneWidget);
    expect(find.text('按住说话（已停用）'), findsOneWidget);

    await _type(tester, 'No sugar, please.');
    await _until(tester, find.textContaining('Iced latte, no sugar'));
    expect(find.byKey(const Key('cafe-field')), findsOneWidget);
    expect(find.byKey(const Key('cafe-send')), findsOneWidget);
  });

  testWidgets(
    'word choice still advances when microphone permission is denied',
    (tester) async {
      await _open(tester, micPermission: const MockMicPermission.denied());

      await tester.ensureVisible(find.byKey(const Key('cafe-choice-c1')));
      await tester.tap(find.byKey(const Key('cafe-choice-c1')));
      await _until(tester, find.textContaining('Do you want anything else'));
      expect(find.textContaining('你：An iced latte, please.'), findsOneWidget);
      expect(find.byKey(const Key('cafe-mic-denied')), findsOneWidget);
      expect(find.byKey(const Key('cafe-choice-c1')), findsOneWidget);
    },
  );
}

Future<void> _open(
  WidgetTester tester, {
  MockMicPermission? micPermission,
}) async {
  tester.view.physicalSize = const Size(844, 390);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    LingowanderApp(
      key: UniqueKey(),
      micPermission: micPermission,
      saveStore: MemoryCafeSaveStore(),
    ),
  );
  await _until(tester, find.byKey(const Key('skeleton-confirm')));
  await tester.tap(find.byKey(const Key('skeleton-confirm')));
  await _until(tester, find.textContaining('Morning. The window seat is free'));
}

Future<void> _holdTalk(WidgetTester tester) async {
  final voice = find.byKey(const Key('cafe-voice'));
  await tester.ensureVisible(voice);
  final gesture = await tester.startGesture(tester.getCenter(voice));
  await tester.pump(const Duration(milliseconds: 40));
  await gesture.up();
  await tester.pump();
}

Future<void> _send(WidgetTester tester) async {
  final send = find.byKey(const Key('cafe-send'));
  await tester.ensureVisible(send);
  await tester.tap(send);
}

Future<void> _type(WidgetTester tester, String text) async {
  final field = find.byKey(const Key('cafe-field'));
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  await _send(tester);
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
