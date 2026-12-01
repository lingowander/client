// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:w1_06_gates/src/baselines.dart';
import 'package:w1_06_gates/src/gate2_page.dart';
import 'package:w1_06_gates/src/mock_audio.dart';

void main() {
  test('on-time TTS chunks have no gap and start inside 300 ms', () {
    final plan = planStream(
      sentenceMs: 480,
      sentenceCount: 3,
      pushMs: 320,
      bufferMs: 40,
    );
    expect(plan.firstPacketMs, lessThan(Baselines.firstSoundMs));
    expect(plan.gapMs, 0);
    expect(plan.passesLatency, isTrue);
    expect(plan.passesGap, isTrue);
  });

  test('a late sentence fails the 150 ms gap line', () {
    final plan = planStream(
      sentenceMs: 480,
      sentenceCount: 2,
      pushMs: 700,
      bufferMs: 40,
    );
    expect(plan.gapMs, greaterThan(Baselines.sentenceGapMs));
    expect(plan.passesGap, isFalse);
  });

  test('continuous sine is click-free and a hard splice is not', () {
    var phase = 0.0;
    final bytes = BytesBuilder();
    for (var i = 0; i < 3; i++) {
      bytes.add(
        sinePcm(duration: const Duration(milliseconds: 200), phase: phase),
      );
      phase = advancePhase(
        duration: const Duration(milliseconds: 200),
        phase: phase,
      );
    }
    expect(inspectS16le(bytes.toBytes()).clickFree, isTrue);

    final head = sinePcm(duration: const Duration(milliseconds: 80));
    final tail = sinePcm(
      duration: const Duration(milliseconds: 80),
      phase: 3.1,
    );
    final joined = Uint8List(head.length + tail.length)
      ..setAll(0, head)
      ..setAll(head.length, tail);
    expect(inspectS16le(joined).clickFree, isFalse);
  });

  test('mock mic start latency is under 200 ms', () {
    final mic = MockMic();
    expect(mic.startLatencyMs, lessThan(Baselines.recordStartMs));
  });

  testWidgets('hold shows the mock record latency and stream plan', (
    tester,
  ) async {
    final mic = MockMic(startLatency: const Duration(milliseconds: 24));
    await tester.pumpWidget(MaterialApp(home: Gate2Page(mic: mic)));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('gate2-hold'))),
    );
    await tester.pump(const Duration(milliseconds: 30));
    expect(find.text('录音中'), findsOneWidget);
    await gesture.up();
    await tester.pump();
    expect(find.textContaining('recordStart:24.0'), findsOneWidget);
    expect(find.textContaining('firstSound:40'), findsOneWidget);
    expect(find.textContaining('gap:0'), findsOneWidget);
    expect(find.textContaining('pass:true'), findsOneWidget);
  });
}
