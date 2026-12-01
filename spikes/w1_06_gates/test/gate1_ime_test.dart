// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:w1_06_gates/src/gate1_page.dart';

void main() {
  testWidgets('typewriter advances by grapheme and skip finishes the line', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Gate1Page(tickMs: 20)));
    await tester.pump(const Duration(milliseconds: 20));
    final shown = tester
        .widget<Text>(find.byKey(const Key('gate1-shown')))
        .data!;
    expect(shown.characters.first, '你');

    await tester.tap(find.byKey(const Key('gate1-dialog')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('gate1-shown'))).data,
      kGate1Lines.first,
    );
  });

  testWidgets('faster speed reveals more characters in the same time', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: Gate1Page(tickMs: 40)));
    await tester.pump(const Duration(milliseconds: 40));
    final slow = tester
        .widget<Text>(find.byKey(const Key('gate1-shown')))
        .data!
        .length;

    await tester.tap(find.byKey(const Key('gate1-speed')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('gate1-speed')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final fast = tester
        .widget<Text>(find.byKey(const Key('gate1-shown')))
        .data!
        .length;
    expect(fast, greaterThan(slow));
  });

  testWidgets('composing survives streaming dialogue', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Gate1Page(tickMs: 20)));
    await tester.pump();
    await tester.showKeyboard(find.byKey(const Key('gate1-field')));
    tester.testTextInput.log.clear();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'nihao',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      ),
    );
    await tester.pump();
    final before = _caret(tester);

    await tester.pump(const Duration(milliseconds: 800));

    final editing = tester
        .state<EditableTextState>(find.byType(EditableText))
        .textEditingValue;
    expect(editing.text, 'nihao');
    expect(editing.composing, const TextRange(start: 0, end: 5));
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('gate1-field')))
          .focusNode!
          .hasFocus,
      isTrue,
    );
    expect(find.textContaining('lost:false'), findsOneWidget);

    final methods = tester.testTextInput.log
        .map((call) => call.method)
        .toList();
    expect(
      methods.where(
        (method) =>
            method == 'TextInput.clearClient' ||
            method == 'TextInput.setClient',
      ),
      isEmpty,
    );
    for (final call in tester.testTextInput.log) {
      if (call.method != 'TextInput.setEditingState') continue;
      final args = call.arguments as Map<dynamic, dynamic>;
      expect(args['text'], 'nihao');
      expect(args['composingBase'], 0);
      expect(args['composingExtent'], 5);
    }

    final after = _caret(tester);
    expect((after.dx - before.dx).abs(), lessThan(1.5));
    expect((after.dy - before.dy).abs(), lessThan(1.5));
  });

  testWidgets('send keeps the preedit and clears the field', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Gate1Page(autoplay: false)),
    );
    await tester.pump();
    await tester.showKeyboard(find.byKey(const Key('gate1-field')));
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '你好abc',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 2, end: 5),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('gate1-send')));
    await tester.pump();

    expect(find.textContaining('sent:你好abc'), findsOneWidget);
    final editing = tester
        .state<EditableTextState>(find.byType(EditableText))
        .textEditingValue;
    expect(editing.text, isEmpty);
    expect(
      editing.composing.isValid && !editing.composing.isCollapsed,
      isFalse,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('gate1-field')))
          .focusNode!
          .hasFocus,
      isTrue,
    );
  });
}

Offset _caret(WidgetTester tester) {
  final state = tester.state<EditableTextState>(find.byType(EditableText));
  final render = state.renderEditable;
  final local = render.getLocalRectForCaret(
    state.textEditingValue.selection.extent,
  );
  return render.localToGlobal(local.topLeft);
}
