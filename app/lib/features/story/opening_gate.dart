// SPDX-License-Identifier: GPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'cafe_audio.dart';
import 'cafe_opening_page.dart';
import 'opening_skeleton_page.dart';

/// Launch flow for this mock slice: default card, then the cafe opening.
///
/// Confirmation is kept only in memory. This version does not persist the
/// skeleton and does not restore a previous cafe session.
class OpeningGate extends StatefulWidget {
  const OpeningGate({super.key, this.audio});

  final CafeAudio? audio;

  @override
  State<OpeningGate> createState() => _OpeningGateState();
}

class _OpeningGateState extends State<OpeningGate> {
  var _confirmed = false;

  @override
  Widget build(BuildContext context) {
    if (!_confirmed) {
      return OpeningSkeletonPage(
        onConfirm: () => setState(() => _confirmed = true),
      );
    }
    return CafeOpeningPage(audio: widget.audio);
  }
}
