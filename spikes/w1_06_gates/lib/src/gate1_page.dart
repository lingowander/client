// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:material_ui/material_ui.dart';

const kGate1Lines = <String>[
  '你终于来了。Hello, traveler 👋',
  '今晚的月色真好，right？🌙✨',
  '一家人并肩走着👨‍👩‍👧，风很轻。',
];

/// The typewriter calls [setState] on the same [State] as the text field.
/// That is the rebuild that drops IME composition if the controller is recreated.
class Gate1Page extends StatefulWidget {
  const Gate1Page({super.key, this.tickMs = 48, this.autoplay = true});

  final int tickMs;
  final bool autoplay;

  @override
  State<Gate1Page> createState() => _Gate1PageState();
}

class _Gate1PageState extends State<Gate1Page> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  var _line = 0;
  var _shown = 0;
  var _speed = 1;
  var _ticksWhileComposing = 0;
  var _focusLostWhileComposing = false;
  final _sent = <String>[];

  bool get _composing {
    final range = _controller.value.composing;
    return range.isValid && !range.isCollapsed;
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _composing && mounted) {
        setState(() => _focusLostWhileComposing = true);
      }
    });
    if (widget.autoplay) _restartTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _restartTimer() {
    _timer?.cancel();
    final ms = (widget.tickMs / _speed).round().clamp(8, widget.tickMs);
    _timer = Timer.periodic(Duration(milliseconds: ms), (_) => _tick());
  }

  void _tick() {
    final chars = kGate1Lines[_line].characters;
    setState(() {
      if (_composing) _ticksWhileComposing++;
      if (_shown < chars.length) {
        _shown++;
      } else {
        _line = (_line + 1) % kGate1Lines.length;
        _shown = 0;
      }
    });
  }

  void _skip() => setState(() => _shown = kGate1Lines[_line].characters.length);

  void _cycleSpeed() {
    setState(() => _speed = _speed == 4 ? 1 : _speed * 2);
    _restartTimer();
  }

  void _send() {
    final text = _controller.text;
    _controller.value = const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
      composing: TextRange.empty,
    );
    setState(() {
      if (text.isNotEmpty) _sent.add(text);
    });
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final visible = kGate1Lines[_line].characters.take(_shown).toString();
    final range = _controller.value.composing;
    return Scaffold(
      appBar: AppBar(title: const Text('第一关 · 输入法与打字机')),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              key: const Key('gate1-dialog'),
              onTap: _skip,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(20),
                color: const Color(0xFF1C2430),
                child: Text(
                  visible.isEmpty ? '…' : visible,
                  key: const Key('gate1-shown'),
                  style: const TextStyle(fontSize: 28, height: 1.4),
                ),
              ),
            ),
          ),
          TextButton(
            key: const Key('gate1-speed'),
            onPressed: _cycleSpeed,
            child: Text('${_speed}x'),
          ),
          Text(
            'composing:${range.start}-${range.end}',
            key: const Key('gate1-composing'),
          ),
          Text(
            'focus:${_focus.hasFocus} ticks:$_ticksWhileComposing lost:$_focusLostWhileComposing',
            key: const Key('gate1-focus'),
          ),
          Text(
            'sent:${_sent.isEmpty ? '' : _sent.last}',
            key: const Key('gate1-sent'),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('gate1-field'),
                    controller: _controller,
                    focusNode: _focus,
                    decoration: const InputDecoration(
                      hintText: '说点什么，组字时对白仍在往下走',
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                IconButton(
                  key: const Key('gate1-send'),
                  onPressed: _send,
                  tooltip: '发送',
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
