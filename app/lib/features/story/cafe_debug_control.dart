// SPDX-License-Identifier: GPL-3.0-only

import 'cafe_debug_listener_stub.dart'
    if (dart.library.io) 'cafe_debug_listener.dart'
    as cafe_debug_listener;
import 'cafe_debug_types.dart';

export 'cafe_debug_types.dart';

/// Opens the debug input channel, or returns null when this build must not
/// listen. A false [enabled] flag also stays quiet, which tests use to show
/// the channel can be left off. It cannot force the channel on in release:
/// [cafeDebugControlAllowed] still has to pass.
///
/// Debug scripts `POST` JSON to `http://127.0.0.1:<port>/input`. The default
/// port is [kCafeDebugPort]. `LINGOWANDER_DEBUG_PORT` overrides it. The body
/// is one action:
///
/// * `{"action":"choice","index":1}` or `id` or `text` — tap that choice
/// * `{"action":"type","text":"Thanks."}` — type, then press send
/// * `{"action":"number","n":1}` — type that choice number, then press send
/// * `{"action":"voice"}` — press and release the mock voice control
/// * `{"action":"restart"}` — the same restart as 「再开一局」
///
/// `{"ok":true,"action":"..."}` means the input was handed to those controls.
/// It does not describe the scene. Screenshot the window after the call
/// returns. Use `127.0.0.1`, not `localhost`.
Future<CafeDebugControl?> startCafeDebugControl({
  bool enabled = true,
  int? port,
}) {
  if (!enabled || !cafeDebugControlAllowed()) {
    return Future<CafeDebugControl?>.value(null);
  }
  return cafe_debug_listener.openCafeDebugListener(port: port);
}
