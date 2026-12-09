// SPDX-License-Identifier: GPL-3.0-only

import 'dart:typed_data';

import 'package:lingo_core/lingo_core.dart';
import 'package:material_ui/material_ui.dart';

import '../input/mock_mic.dart';
import 'cafe_bundle.dart';

const _knownExpressions = <String>{
  'neutral',
  'smile',
  'happy',
  'surprised',
  'sad',
  'troubled',
};

/// Phone screen for the mock cafe opening.
///
/// Turns come from [CafeSession]. Typing, choice buttons, and the mock
/// hold-to-talk control all call [CafeSession.submit].
class CafeOpeningPage extends StatefulWidget {
  const CafeOpeningPage({super.key, this.mic});

  final MockMic? mic;

  @override
  State<CafeOpeningPage> createState() => _CafeOpeningPageState();
}

class _CafeOpeningPageState extends State<CafeOpeningPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  late final MockMic _mic = widget.mic ?? MockMic();

  CafeSession? _session;
  PlayedTurn? _turn;
  final List<PlayedTurn> _history = [];
  var _busy = false;
  var _resolved = false;
  var _holding = false;
  var _bootId = 0;
  String? _error;
  String? _voiceStatus;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _bootId++;
    _session?.close();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final id = ++_bootId;
    try {
      final session = await openMockCafe();
      if (id != _bootId || !mounted) {
        await session.close();
        return;
      }
      final opening = await session.open();
      if (id != _bootId || !mounted) {
        await session.finish('incomplete');
        return;
      }
      setState(() {
        _session = session;
        _turn = opening;
        _history
          ..clear()
          ..add(opening);
        _resolved = opening.resolved;
        _error = null;
        _busy = false;
        _voiceStatus = null;
      });
    } catch (error) {
      if (id != _bootId || !mounted) return;
      setState(() => _error = '$error');
    }
  }

  Future<void> _restart() async {
    final old = _session;
    _session = null;
    _bootId++;
    await old?.close();
    if (!mounted) return;
    setState(() {
      _turn = null;
      _history.clear();
      _resolved = false;
      _error = null;
      _busy = false;
      _voiceStatus = null;
      _holding = false;
    });
    await _boot();
  }

  List<_Line> _lines(PlayedTurn turn) {
    final raw = turn.output['lines'];
    if (raw is! List) return const [];
    final lines = <_Line>[];
    for (final line in raw) {
      if (line is! Map) continue;
      final text = line['text'];
      if (text is! String || text.isEmpty) continue;
      final expression = line['expression'];
      lines.add(
        _Line(
          expression is String && _knownExpressions.contains(expression)
              ? expression
              : 'neutral',
          text,
        ),
      );
    }
    return lines;
  }

  List<_Choice> _choices(PlayedTurn turn) {
    final raw = turn.output['choices'];
    if (raw is! List) return const [];
    final choices = <_Choice>[];
    for (final choice in raw) {
      if (choice is! Map) continue;
      final text = choice['text'];
      if (text is! String || text.isEmpty) continue;
      final id = choice['id'];
      choices.add(_Choice(id is String ? id : text, text));
    }
    return choices;
  }

  String _modeLabel(PlayedTurn turn) {
    switch (turn.output['input_mode_hint']) {
      case 'word_choice':
        return '选字';
      case 'voice':
        return '语音';
      case 'typing':
        return '打字';
      default:
        return '打字';
    }
  }

  String _spriteExpression(PlayedTurn turn) {
    final lines = _lines(turn);
    if (lines.isEmpty) return 'smile';
    return lines.last.expression;
  }

  /// Mock recognition: the first choice when Mika offered one, otherwise
  /// the closing line the CLI example uses. This is not speech-to-text.
  String _mockTranscript(PlayedTurn turn) {
    final choices = _choices(turn);
    if (choices.isNotEmpty) return choices.first.text;
    return 'Thanks.';
  }

  Future<void> _submit(String input) async {
    final session = _session;
    final trimmed = input.trim();
    if (session == null || _busy || _resolved || trimmed.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final played = await session.submit(trimmed);
      if (!mounted) {
        if (played.resolved) await session.finish('resolved');
        return;
      }
      setState(() {
        _turn = played;
        _history.add(played);
        _resolved = played.resolved;
        _busy = false;
      });
      if (played.resolved) await session.finish('resolved');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$error';
      });
    }
  }

  void _sendTyped() {
    final turn = _turn;
    if (turn == null) return;
    final input = interpretPlayerInput(_controller.text, turn.output);
    _controller.value = const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
      composing: TextRange.empty,
    );
    _submit(input);
    _focus.requestFocus();
  }

  Future<void> _voiceDown() async {
    if (_holding || _busy || _resolved || _turn == null) return;
    _holding = true;
    await _mic.down();
    if (!_holding || !mounted) return;
    setState(() => _voiceStatus = '录音中（mock）');
  }

  void _voiceUp() {
    if (!_holding) return;
    _holding = false;
    final turn = _turn;
    if (turn == null) return;
    final Uint8List pcm = _mic.up();
    final transcript = _mockTranscript(turn);
    setState(() {
      _voiceStatus = 'mock 识别 ${pcm.length} 字节：$transcript';
    });
    _controller.value = const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
      composing: TextRange.empty,
    );
    _submit(transcript);
  }

  @override
  Widget build(BuildContext context) {
    final turn = _turn;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(flex: 2, child: _stage(turn)),
            Expanded(
              flex: 3,
              child: ColoredBox(
                color: const Color(0xF0101820),
                child: turn == null ? _pending() : _panel(turn),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stage(PlayedTurn? turn) {
    final expression = turn == null ? 'smile' : _spriteExpression(turn);
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/placeholder/bg_cafe_1920x1080.webp',
          key: const Key('cafe-background'),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
        Align(
          alignment: const Alignment(0, 0.9),
          child: Image.asset(
            'assets/placeholder/mika_$expression.png',
            key: const Key('cafe-sprite'),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        const Positioned(
          left: 12,
          top: 12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xCC101820),
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text('星猫咖馆', key: Key('cafe-place')),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pending() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(_error!, key: const Key('cafe-error')),
      );
    }
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(key: Key('cafe-loading')),
          SizedBox(height: 12),
          Text('正在开场…'),
        ],
      ),
    );
  }

  Widget _panel(PlayedTurn turn) {
    final choices = _choices(turn);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('cafe-log'),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            children: [for (final beat in _history) ..._beatTiles(beat)],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(_error!, key: const Key('cafe-error')),
          ),
        if (_resolved)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('这一场到这里。', key: Key('cafe-done')),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('cafe-restart'),
                  onPressed: _restart,
                  child: const Text('再开一局'),
                ),
              ],
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '建议：${_modeLabel(turn)}。打字、选字、按住说话都可以。',
              key: const Key('cafe-mode'),
            ),
          ),
          if (choices.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final choice in choices)
                    OutlinedButton(
                      key: Key('cafe-choice-${choice.id}'),
                      onPressed: _busy ? null : () => _submit(choice.text),
                      child: Text(choice.text),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('cafe-field'),
                    controller: _controller,
                    focusNode: _focus,
                    enabled: !_busy,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _sendTyped(),
                    decoration: const InputDecoration(
                      hintText: '打字，或输入选项序号',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('cafe-send'),
                  onPressed: _busy ? null : _sendTyped,
                  child: const Text('发送'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Listener(
              key: const Key('cafe-voice'),
              onPointerDown: (_) => _voiceDown(),
              onPointerUp: (_) => _voiceUp(),
              onPointerCancel: (_) => _voiceUp(),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _holding
                      ? const Color(0xFF8C3A3A)
                      : const Color(0xFF245C66),
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                ),
                child: SizedBox(
                  height: 48,
                  child: Center(child: Text(_holding ? '松开送出' : '按住说话（mock）')),
                ),
              ),
            ),
          ),
          if (_voiceStatus != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                _voiceStatus!,
                key: const Key('cafe-voice-status'),
                style: const TextStyle(fontSize: 12),
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                '语音不使用麦克风，也不做识别。松开后送出一段 mock 文本。',
                key: Key('cafe-voice-note'),
                style: TextStyle(fontSize: 12),
              ),
            ),
        ],
      ],
    );
  }

  List<Widget> _beatTiles(PlayedTurn beat) {
    final tiles = <Widget>[];
    if (beat.playerInput.isNotEmpty) {
      tiles.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('你：${beat.playerInput}'),
        ),
      );
    }
    for (final line in _lines(beat)) {
      tiles.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text('Mika：${line.text}'),
        ),
      );
    }
    return tiles;
  }
}

class _Line {
  const _Line(this.expression, this.text);

  final String expression;
  final String text;
}

class _Choice {
  const _Choice(this.id, this.text);

  final String id;
  final String text;
}
