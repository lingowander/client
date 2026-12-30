// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'features/save_sync/cafe_save.dart';
import 'features/story/cafe_audio.dart';
import 'features/story/cafe_chrome.dart';
import 'features/story/cafe_memoir.dart';
import 'features/story/cafe_opening_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(applyCafeChrome());
  runApp(const LingowanderApp());
}

/// Offline cafe opening. No account, no model vendor.
class LingowanderApp extends StatelessWidget {
  const LingowanderApp({super.key, this.audio, this.saveStore, this.language});

  final CafeAudio? audio;
  final CafeSaveStore? saveStore;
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
      home: CafeOpeningPage(
        audio: audio,
        saveStore: saveStore,
        language: language,
      ),
    );
  }
}
