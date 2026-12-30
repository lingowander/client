// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'features/input/mock_mic_permission.dart';
import 'features/save_sync/cafe_save.dart';
import 'features/story/cafe_audio.dart';
import 'features/story/cafe_chrome.dart';
import 'features/story/cafe_debug_control.dart';
import 'features/story/cafe_memoir.dart';
import 'features/story/opening_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(applyCafeChrome());
  // Debug only. Release and profile do not listen. The reply is an
  // acknowledgement that input was delivered; screenshot the window to see it.
  if (kDebugMode) {
    unawaited(startCafeDebugControl());
  }
  runApp(const LingowanderApp());
}

/// Offline cafe opening. No account, no model vendor.
class LingowanderApp extends StatelessWidget {
  const LingowanderApp({
    super.key,
    this.audio,
    this.saveStore,
    this.micPermission,
    this.language,
  });

  final CafeAudio? audio;
  final CafeSaveStore? saveStore;
  final MockMicPermission? micPermission;
  final CafeCurrentLanguage? language;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '语遇',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF245C66),
          brightness: Brightness.dark,
        ),
        brightness: Brightness.dark,
        visualDensity: VisualDensity.compact,
      ),
      home: OpeningGate(
        audio: audio,
        saveStore: saveStore,
        micPermission: micPermission,
        language: language,
      ),
    );
  }
}
