// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Shared playback channel. Android uses MediaPlayer. macOS uses
/// AVAudioPlayer. The host plays a local wav. It does not record.
const kCafeAudioChannel = 'com.lingowander/cafe_audio';

const kCafeAdvanceAsset = 'assets/audio/cafe_advance.wav';

/// Where [CafeAudio] sends the advance blip.
enum CafeAudioRoute {
  /// Android and macOS runners register [kCafeAudioChannel].
  channel,

  /// Hosts that do not ship a player. The blip is skipped.
  silent,
}

CafeAudioRoute cafeAudioRoute({TargetPlatform? platform}) {
  switch (platform ?? defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.macOS:
      return CafeAudioRoute.channel;
    case TargetPlatform.fuchsia:
    case TargetPlatform.iOS:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return CafeAudioRoute.silent;
  }
}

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

class _SilentCafeWavPlayer implements CafeWavPlayer {
  const _SilentCafeWavPlayer();

  @override
  Future<void> playWav(Uint8List wav) async {}
}

CafeWavPlayer _playerFor(CafeAudioRoute route) {
  switch (route) {
    case CafeAudioRoute.channel:
      return const PlatformCafeWavPlayer();
    case CafeAudioRoute.silent:
      return const _SilentCafeWavPlayer();
  }
}

/// Offline advance blip. The bytes come from the app asset, not a model.
class CafeAudio {
  CafeAudio({CafeWavPlayer? player, CafeAudioRoute? route})
    : _player = player ?? _playerFor(route ?? cafeAudioRoute());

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
      // Android or macOS was expected to play, but this runner has no
      // player. Dialogue still advances.
    } on PlatformException {
      // The host rejected this clip. Dialogue still advances.
    }
  }
}
