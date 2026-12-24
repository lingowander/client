// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/services.dart';

/// Android playback channel. The host plays a local wav. It does not record.
const kCafeAudioChannel = 'com.lingowander/cafe_audio';

const kCafeAdvanceAsset = 'assets/audio/cafe_advance.wav';

/// Plays one PCM wav clip. Implementations must not open a microphone.
abstract class CafeWavPlayer {
  Future<void> playWav(Uint8List wav);
}

class PlatformCafeWavPlayer implements CafeWavPlayer {
  const PlatformCafeWavPlayer();

  static const MethodChannel _channel = MethodChannel(kCafeAudioChannel);

  @override
  Future<void> playWav(Uint8List wav) {
    return _channel.invokeMethod<void>('playWav', wav);
  }
}

/// Offline advance blip. The bytes come from the app asset, not a model.
class CafeAudio {
  CafeAudio({CafeWavPlayer? player})
    : _player = player ?? const PlatformCafeWavPlayer();

  final CafeWavPlayer _player;
  Uint8List? _wav;
  Future<void>? _loading;

  Future<void> load() {
    return _loading ??= _read();
  }

  Future<void> _read() async {
    final data = await rootBundle.load(kCafeAdvanceAsset);
    _wav = Uint8List.fromList(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  /// Plays the local blip. A missing host player does not block the turn.
  Future<void> playAdvance() async {
    try {
      await load();
      final wav = _wav;
      if (wav == null || wav.isEmpty) return;
      await _player.playWav(wav);
    } on MissingPluginException {
      // Desktop tests and hosts that do not ship the Android player.
    } on PlatformException {
      // The phone rejected this clip. Dialogue still advances.
    }
  }
}
