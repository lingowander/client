// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;
import 'dart:typed_data';

import 'baselines.dart';

const kPcmRate = 24000;

Uint8List sinePcm({
  required Duration duration,
  double freqHz = 440,
  double amplitude = 0.35,
  double phase = 0,
}) {
  final count = (kPcmRate * duration.inMicroseconds / 1000000).round();
  final out = ByteData(count * 2);
  final step = 2 * math.pi * freqHz / kPcmRate;
  var cursor = phase;
  for (var i = 0; i < count; i++) {
    final sample = (math.sin(cursor) * amplitude * 32767).round().clamp(
      -32767,
      32767,
    );
    out.setInt16(i * 2, sample, Endian.little);
    cursor += step;
  }
  return out.buffer.asUint8List();
}

double advancePhase({
  required Duration duration,
  double freqHz = 440,
  double phase = 0,
}) {
  final count = (kPcmRate * duration.inMicroseconds / 1000000).round();
  return phase + (2 * math.pi * freqHz / kPcmRate) * count;
}

class PcmInspection {
  const PcmInspection({
    required this.maxAbsDelta,
    required this.maxInternalSilenceMs,
    required this.peakAbs,
  });

  final int maxAbsDelta;
  final int maxInternalSilenceMs;
  final int peakAbs;

  bool get clickFree => maxAbsDelta < Baselines.clickDelta;
}

PcmInspection inspectS16le(Uint8List bytes, {int silenceAbs = 400}) {
  final count = bytes.length ~/ 2;
  if (count < 2) {
    return const PcmInspection(
      maxAbsDelta: 0,
      maxInternalSilenceMs: 0,
      peakAbs: 0,
    );
  }
  final data = ByteData.sublistView(bytes);
  final window = math.max(1, kPcmRate ~/ 100);
  final peaks = <int>[];
  var maxDelta = 0;
  var peak = 0;
  var windowPeak = 0;
  var previous = data.getInt16(0, Endian.little);
  peak = previous.abs();
  for (var i = 1; i < count; i++) {
    final sample = data.getInt16(i * 2, Endian.little);
    final delta = (sample - previous).abs();
    if (delta > maxDelta) maxDelta = delta;
    final abs = sample.abs();
    if (abs > peak) peak = abs;
    if (abs > windowPeak) windowPeak = abs;
    previous = sample;
    if (i % window == 0) {
      peaks.add(windowPeak);
      windowPeak = 0;
    }
  }
  if (windowPeak > 0) peaks.add(windowPeak);
  var start = 0;
  while (start < peaks.length && peaks[start] < silenceAbs) {
    start++;
  }
  var end = peaks.length - 1;
  while (end > start && peaks[end] < silenceAbs) {
    end--;
  }
  var best = 0;
  var run = 0;
  for (var i = start; i <= end; i++) {
    if (peaks[i] < silenceAbs) {
      run++;
      if (run > best) best = run;
    } else {
      run = 0;
    }
  }
  return PcmInspection(
    maxAbsDelta: maxDelta,
    maxInternalSilenceMs: (best * window * 1000 / kPcmRate).round(),
    peakAbs: peak,
  );
}

class StreamPlan {
  const StreamPlan({
    required this.firstPacketMs,
    required this.gapMs,
    required this.passesLatency,
    required this.passesGap,
  });

  final double firstPacketMs;
  final double gapMs;
  final bool passesLatency;
  final bool passesGap;
}

/// Local stand-in for a TTS stream. The first chunk is available at t=0.
/// Playback starts after [bufferMs]. Later sentences arrive every [pushMs].
StreamPlan planStream({
  required double sentenceMs,
  required int sentenceCount,
  required double pushMs,
  required double bufferMs,
}) {
  var queuedUntil = 0.0;
  var gap = 0.0;
  for (var i = 0; i < sentenceCount; i++) {
    final arrival = i * pushMs;
    final playhead = math.max(0.0, arrival - bufferMs);
    if (playhead > queuedUntil) gap += playhead - queuedUntil;
    queuedUntil = math.max(queuedUntil, playhead) + sentenceMs;
  }
  return StreamPlan(
    firstPacketMs: bufferMs,
    gapMs: gap,
    passesLatency: bufferMs < Baselines.firstSoundMs,
    passesGap: gap < Baselines.sentenceGapMs,
  );
}

class MockMic {
  MockMic({this.startLatency = const Duration(milliseconds: 24)});

  final Duration startLatency;
  final _clock = Stopwatch();
  var recording = false;

  /// Identifies the in-flight press. [up] bumps it so a [down] that finishes
  /// after the finger is already up cannot start recording.
  var _session = 0;

  Future<void> down() async {
    final session = ++_session;
    _clock
      ..reset()
      ..start();
    await Future<void>.delayed(startLatency);
    if (session != _session) return;
    recording = true;
  }

  /// PCM covering the time from [down] returning until [up].
  Uint8List up() {
    _session++;
    recording = false;
    final held = _clock.elapsed - startLatency;
    final duration = held.isNegative ? Duration.zero : held;
    return sinePcm(
      duration: duration < const Duration(milliseconds: 20)
          ? const Duration(milliseconds: 20)
          : duration,
    );
  }

  double get startLatencyMs => startLatency.inMicroseconds / 1000;
}
