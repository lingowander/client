// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../input/mock_mic_permission.dart';
import '../save_sync/cafe_save.dart';
import 'cafe_audio.dart';
import 'cafe_memoir.dart';
import 'cafe_opening_page.dart';
import 'opening_skeleton_page.dart';

/// Launch flow for this mock slice: default card, then the cafe opening.
///
/// A recognized local cafe save skips the default card and resumes that
/// progress. A missing, corrupt, or unknown save is no usable progress, so
/// the default card still appears. Confirmation is kept only in memory.
/// This version does not persist the skeleton.
class OpeningGate extends StatefulWidget {
  const OpeningGate({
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
  State<OpeningGate> createState() => _OpeningGateState();
}

class _OpeningGateState extends State<OpeningGate> {
  var _confirmed = false;
  var _checkedSave = false;

  CafeSaveStore get _saves => widget.saveStore ?? defaultCafeSaveStore();

  @override
  void initState() {
    super.initState();
    unawaited(_resumeIfSaved());
  }

  Future<void> _resumeIfSaved() async {
    CafeOpeningSave? save;
    try {
      save = await _saves.load();
    } catch (_) {
      save = null;
    }
    if (!mounted) return;
    setState(() {
      _checkedSave = true;
      _confirmed = save != null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_checkedSave) {
      return const Scaffold(
        backgroundColor: Color(0xFF000000),
        body: SizedBox.expand(),
      );
    }
    if (!_confirmed) {
      return OpeningSkeletonPage(
        onConfirm: () => setState(() => _confirmed = true),
      );
    }
    return CafeOpeningPage(
      audio: widget.audio,
      saveStore: widget.saveStore,
      micPermission: widget.micPermission,
      language: widget.language,
    );
  }
}
