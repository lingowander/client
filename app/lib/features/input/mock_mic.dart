// SPDX-License-Identifier: GPL-3.0-only

import 'dart:math' as math;
import 'dart:typed_data';

/// Local stand-in copied from the behavior of `spikes/w1_06_gates`.
///
/// There is no microphone permission and no speech recognizer. A press is
/// treated as started after [startLatency]. Release returns 24 kHz sine PCM
/// covering the time the button was held.
const int kMockPcmRate = 24000;

class MockMic {
  MockMic({this.startLatency = const Duration(milliseconds: 24)});

  final Duration startLatency;
  final Stopwatch _clock = Stopwatch();
  var _epoch = 0;
  var recording = false;

  Future<void> down() async {
    final epoch = ++_epoch;
    _clock
      ..reset()
      ..start();
    await Future<void>.delayed(startLatency);
    if (epoch != _epoch) return;
    recording = true;
  }

  /// PCM from the moment [down] was asked to start until release.
  /// A release that wins the race with [startLatency] still returns a short clip.
  Uint8List up() {
    _epoch++;
    recording = false;
    final held = _clock.elapsed - startLatency;
    final duration = held.isNegative ? Duration.zero : held;
    return _sinePcm(
      duration: duration < const Duration(milliseconds: 20)
          ? const Duration(milliseconds: 20)
          : duration,
    );
  }

  double get startLatencyMs => startLatency.inMicroseconds / 1000;
}

Uint8List _sinePcm({
  required Duration duration,
  double freqHz = 440,
  double amplitude = 0.35,
}) {
  final count = (kMockPcmRate * duration.inMicroseconds / 1000000).round();
  final out = ByteData(count * 2);
  final step = 2 * math.pi * freqHz / kMockPcmRate;
  var cursor = 0.0;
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
