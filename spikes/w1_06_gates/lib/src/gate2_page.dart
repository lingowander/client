// SPDX-License-Identifier: GPL-3.0-only

import 'package:material_ui/material_ui.dart';

import 'baselines.dart';
import 'mock_audio.dart';

class Gate2Page extends StatefulWidget {
  const Gate2Page({super.key, this.mic, this.plan});

  final MockMic? mic;
  final StreamPlan? plan;

  @override
  State<Gate2Page> createState() => _Gate2PageState();
}

class _Gate2PageState extends State<Gate2Page> {
  late final MockMic _mic = widget.mic ?? MockMic();
  var _holding = false;
  var _status = '按住录音。松开后用本地 PCM 回放模拟。';
  double? _recordStartMs;

  StreamPlan get _plan =>
      widget.plan ??
      planStream(sentenceMs: 480, sentenceCount: 3, pushMs: 320, bufferMs: 40);

  Future<void> _down() async {
    if (_holding) return;
    _holding = true;
    await _mic.down();
    // Release during the start delay already wrote the criterion line.
    // A late completion must not paint 「录音中」 over it.
    if (!mounted || !_holding) return;
    setState(() {
      _recordStartMs = _mic.startLatencyMs;
      _status = '录音中';
    });
  }

  void _up() {
    if (!_holding) return;
    _holding = false;
    final pcm = _mic.up();
    final plan = _plan;
    setState(() {
      _status =
          'recordStart:${_recordStartMs?.toStringAsFixed(1) ?? ''} '
          'bytes:${pcm.length} '
          'firstSound:${plan.firstPacketMs.toStringAsFixed(0)} '
          'gap:${plan.gapMs.toStringAsFixed(0)} '
          'pass:${_recordStartMs != null && _recordStartMs! < Baselines.recordStartMs && plan.passesLatency && plan.passesGap}';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('第二关 · 录音与流式播放')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_status, key: const Key('gate2-status')),
            const Spacer(),
            Listener(
              key: const Key('gate2-hold'),
              onPointerDown: (_) => _down(),
              onPointerUp: (_) => _up(),
              onPointerCancel: (_) => _up(),
              child: Container(
                height: 140,
                alignment: Alignment.center,
                color: _holding
                    ? const Color(0xFF8C3A3A)
                    : const Color(0xFF245C66),
                child: Text(
                  _holding ? '松开回放' : '按住录音',
                  style: const TextStyle(fontSize: 28),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
