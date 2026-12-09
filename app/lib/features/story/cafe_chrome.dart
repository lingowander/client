// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/services.dart';

/// Landscape only. Phones honor this together with the manifest lock.
const kCafeLandscape = <DeviceOrientation>[
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

/// Full-bleed landscape. Older Android builds hide the system bars.
/// Android 16 keeps a transparent bar and still draws the scene underneath.
Future<void> applyCafeChrome() async {
  try {
    await SystemChrome.setPreferredOrientations(kCafeLandscape);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  } on MissingPluginException {
    // Widget tests and hosts without a window.
  } on PlatformException {
    // The embedder rejected a mode. The scene still fills the window.
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      systemNavigationBarColor: Color(0x00000000),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
}
