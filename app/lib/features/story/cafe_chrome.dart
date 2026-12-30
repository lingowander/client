// SPDX-License-Identifier: GPL-3.0-only

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Landscape only. Phones honor this together with the manifest lock.
const kCafeLandscape = <DeviceOrientation>[
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

/// macOS runner channel. Android does not implement it.
const kCafeWindowChannel = 'com.lingowander/cafe_window';

/// Asks the macOS runner to cover the display and enter fullscreen.
const kEnterLandscapeFullscreen = 'enterLandscapeFullscreen';

/// Which host is drawing the cafe.
enum CafeHostKind { android, macOS, other }

/// Chrome applied at startup. Every host still locks landscape and asks for
/// immersive bars. Only macOS also enters a fullscreen space: SystemChrome
/// leaves the nib's 800×600 window in place.
class CafeChromePlan {
  const CafeChromePlan({
    required this.lockLandscape,
    required this.immersiveBars,
    required this.enterMacosLandscapeFullscreen,
  });

  final bool lockLandscape;
  final bool immersiveBars;
  final bool enterMacosLandscapeFullscreen;
}

CafeHostKind cafeHostKind({TargetPlatform? platform}) {
  switch (platform ?? defaultTargetPlatform) {
    case TargetPlatform.android:
      return CafeHostKind.android;
    case TargetPlatform.macOS:
      return CafeHostKind.macOS;
    case TargetPlatform.fuchsia:
    case TargetPlatform.iOS:
    case TargetPlatform.linux:
    case TargetPlatform.windows:
      return CafeHostKind.other;
  }
}

CafeChromePlan cafeChromePlan(CafeHostKind host) {
  final fullscreen = host == CafeHostKind.macOS;
  return CafeChromePlan(
    lockLandscape: true,
    immersiveBars: true,
    enterMacosLandscapeFullscreen: fullscreen,
  );
}

/// Full-bleed landscape. Older Android builds hide the system bars.
/// Android 16 keeps a transparent bar and still draws the scene underneath.
/// macOS enters a landscape fullscreen space through [kCafeWindowChannel].
Future<void> applyCafeChrome({CafeHostKind? host}) async {
  final plan = cafeChromePlan(host ?? cafeHostKind());
  try {
    if (plan.lockLandscape) {
      await SystemChrome.setPreferredOrientations(kCafeLandscape);
    }
    if (plan.immersiveBars) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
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
  if (!plan.enterMacosLandscapeFullscreen) return;
  try {
    await const MethodChannel(kCafeWindowChannel)
        .invokeMethod<void>(kEnterLandscapeFullscreen);
  } on MissingPluginException {
    // Linux tests, and a macOS runner that has not registered the channel.
  } on PlatformException {
    // The window rejected fullscreen. The scene still fills the frame.
  }
}
