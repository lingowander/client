// SPDX-License-Identifier: GPL-3.0-only

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lingo_core/lingo_core.dart';
import 'package:material_ui/material_ui.dart';

import '../input/mock_mic.dart';
import '../input/mock_mic_permission.dart';
import '../save_sync/cafe_save.dart';
import 'cafe_audio.dart';
import 'cafe_bundle.dart';
import 'cafe_chrome.dart';
import 'cafe_debug_types.dart';
import 'cafe_memoir.dart';

const _knownExpressions = <String>{
  'neutral',
  'smile',
  'happy',
  'surprised',
  'sad',
  'troubled',
};

const _dialogueColor = Color(0xB4101820);

/// How cafe dialogue shows an existing `translation`. The default is hold,
/// matching the narrative note that the default tier is long-press.
enum CafeTranslationMode {
  /// Show every line that already has a translation, under the original.
  always,

  /// Hide translations.
  off,

  /// Hide translations until the player long-presses that line.
  hold,
}

/// Full-screen cafe opening. The picture fills the window. Dialogue, the
/// three inputs, and the local blip sit on top of it.
class CafeOpeningPage extends StatefulWidget {
  const CafeOpeningPage({
    super.key,
    this.mic,
    this.audio,
    this.saveStore,
    this.micPermission,
    this.language,
  });

  final MockMic? mic;
  final CafeAudio? audio;
  final CafeSaveStore? saveStore;
  final MockMicPermission? micPermission;
  final CafeCurrentLanguage? language;

  @override
  State<CafeOpeningPage> createState() => _CafeOpeningPageState();
}

class _CafeOpeningPageState extends State<CafeOpeningPage> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focus = FocusNode();
  late final MockMic _mic = widget.mic ?? MockMic();
  late final CafeAudio _audio = widget.audio ?? CafeAudio();
  late final CafeSaveStore _saves = widget.saveStore ?? defaultCafeSaveStore();
  late final MockMicPermission _micPermission =
      widget.micPermission ?? const MockMicPermission();
  late final CafeCurrentLanguage _language =
      widget.language ?? CafeCurrentLanguage();
  final CafeMemoirLog _memoir = CafeMemoirLog();

  bool get _micGranted => _micPermission.granted;

  CafeSession? _session;
  PlayedTurn? _turn;
  PlayedTurn? _cued;
  final List<PlayedTurn> _history = [];
  var _busy = false;
  var _resolved = false;
  var _holding = false;
  var _bootId = 0;
  var _visualsVisible = true;
  var _memoirOpen = false;
  var _translationMode = CafeTranslationMode.hold;
  String? _heldLineKey;
  String? _error;
  String? _voiceStatus;
  _CafeDebugTarget? _debugTarget;

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      _debugTarget = _CafeDebugTarget(this);
      CafeDebugHub.register(_debugTarget!);
    }
    unawaited(applyCafeChrome());
    unawaited(_audio.load());
    _boot();
  }

  @override
  void dispose() {
    final target = _debugTarget;
    if (target != null) CafeDebugHub.unregister(target);
    _bootId++;
    _session?.close();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final id = ++_bootId;
    try {
      final restored = await _restore(id);
      if (id != _bootId || !mounted) return;
      if (restored) return;
      await _startFresh(id);
    } catch (error) {
      if (id != _bootId || !mounted) return;
      setState(() => _error = '$error');
    }
  }

  /// Replays a recognized save. A bad save returns false so [_startFresh] runs.
  Future<bool> _restore(int id) async {
    CafeOpeningSave? save;
    try {
      save = await _saves.load();
    } catch (_) {
      save = null;
    }
    if (save == null) return false;

    CafeSession? session;
    try {
      session = await openMockCafe();
      if (id != _bootId || !mounted) {
        await session.close();
        return true;
      }
      final history = <PlayedTurn>[];
      var played = await session.open();
      history.add(played);
      for (final input in save.playerInputs) {
        if (played.resolved) {
          await session.close();
          return false;
        }
        played = await session.submit(input);
        history.add(played);
      }
      if (!cafeSaveMatchesHistory(save, history)) {
        await session.close();
        return false;
      }
      if (id != _bootId || !mounted) {
        if (played.resolved) {
          await session.finish('resolved');
        } else {
          await session.finish('incomplete');
        }
        return true;
      }
      if (played.resolved) await session.finish('resolved');
      setState(() {
        _session = session;
        _turn = played;
        _cued = played;
        _history
          ..clear()
          ..addAll(history);
        // Memoir is not in the save. Rebuild once from the restored beats so
        // redisplayed dialogue is not appended onto leftover entries.
        _rebuildMemoir(history);
        _memoirOpen = false;
        _resolved = played.resolved;
        _error = null;
        _busy = false;
        _voiceStatus = null;
      });
      return true;
    } catch (_) {
      await session?.close();
      return false;
    }
  }

  Future<void> _startFresh(int id) async {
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
      _memoir.clear();
      _recordBeat(opening, beatIndex: 0);
      _memoirOpen = false;
      _resolved = opening.resolved;
      _error = null;
      _busy = false;
      _voiceStatus = null;
    });
    _cue(opening);
    await _persist();
  }

  Future<void> _persist() async {
    if (_history.isEmpty) return;
    try {
      await _saves.save(CafeOpeningSave.fromHistory(_history));
    } catch (_) {
      // Local progress is best-effort. The scene keeps going.
    }
  }

  Future<void> _restart() async {
    final old = _session;
    _session = null;
    _bootId++;
    await old?.close();
    await _saves.clear();
    if (!mounted) return;
    setState(() {
      _turn = null;
      _cued = null;
      _history.clear();
      _memoir.clear();
      _memoirOpen = false;
      _resolved = false;
      _error = null;
      _busy = false;
      _voiceStatus = null;
      _holding = false;
      _heldLineKey = null;
    });
    await _boot();
  }

  void _cue(PlayedTurn turn) {
    if (identical(_cued, turn)) return;
    _cued = turn;
    unawaited(_audio.playAdvance());
  }

  void _recordBeat(
    PlayedTurn beat, {
    required int beatIndex,
    PlayedTurn? previous,
  }) {
    final lines = _lines(beat);
    _memoir.recordBeat(
      momentId: 'b$beatIndex',
      originalLang: _language.code,
      playerInput: beat.playerInput,
      playerLang: _playerDisplayedLang(beat.playerInput, previous),
      lineTexts: [for (final line in lines) line.text],
      lines: [
        for (final line in lines)
          MemoirShownLine(
            text: line.text,
            lang: cafeDisplayedOriginalLang(
              line.text,
              declaredLang: line.lang,
              fallbackLang: _language.code,
            ),
          ),
      ],
    );
  }

  /// Player original language follows the shown input, not a tag-only change.
  String _playerDisplayedLang(String input, PlayedTurn? previous) {
    if (input.isEmpty) {
      return cafeDisplayedOriginalLang(input, fallbackLang: _language.code);
    }
    if (previous != null) {
      for (final choice in _choices(previous)) {
        if (choice.text == input) {
          return cafeDisplayedOriginalLang(
            input,
            declaredLang: choice.lang,
            fallbackLang: _language.code,
          );
        }
      }
    }
    return cafeDisplayedOriginalLang(input, fallbackLang: _language.code);
  }

  /// Restored progress redisplays old dialogue. Memoir is not persisted, so
  /// this rebuilds the in-memory log from those beats instead of appending.
  void _rebuildMemoir(List<PlayedTurn> history) {
    _memoir.clear();
    for (var i = 0; i < history.length; i++) {
      _recordBeat(
        history[i],
        beatIndex: i,
        previous: i == 0 ? null : history[i - 1],
      );
    }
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
      final translation = line['translation'];
      final lineId = line['line_id'];
      final lang = line['lang'];
      lines.add(
        _Line(
          expression is String && _knownExpressions.contains(expression)
              ? expression
              : 'neutral',
          text,
          lineId is String ? lineId : '',
          translation is String && translation.isNotEmpty ? translation : null,
          lang is String ? lang : '',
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
      final lang = choice['lang'];
      choices.add(
        _Choice(id is String ? id : text, text, lang is String ? lang : ''),
      );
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
        _recordBeat(
          played,
          beatIndex: _history.length - 1,
          previous: _history.length >= 2 ? _history[_history.length - 2] : null,
        );
        _resolved = played.resolved;
        _busy = false;
        _heldLineKey = null;
      });
      _cue(played);
      await _persist();
      if (played.resolved) await session.finish('resolved');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '$error';
      });
    }
  }

  Future<void> _sendTyped() async {
    final turn = _turn;
    if (turn == null) return;
    final input = interpretPlayerInput(_controller.text, turn.output);
    _controller.value = const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
      composing: TextRange.empty,
    );
    final pending = _submit(input);
    if (mounted) _focus.requestFocus();
    await pending;
  }

  Future<void> _voiceDown() async {
    if (!_micGranted || _holding || _busy || _resolved || _turn == null) {
      return;
    }
    _holding = true;
    await _mic.down();
    if (!_holding || !mounted) return;
    setState(() => _voiceStatus = '录音中（mock）');
  }

  void _voiceUp() {
    if (!_micGranted || !_holding) return;
    _holding = false;
    final turn = _turn;
    if (turn == null) return;
    final Uint8List pcm = _mic.up();
    final transcript = _mockTranscript(turn);
    setState(() {
      _voiceStatus = 'mock 识别 ${pcm.length} 字节：$transcript';
    });
    // Recognition stays in the field so the player can edit it before send.
    _controller.value = TextEditingValue(
      text: transcript,
      selection: TextSelection.collapsed(offset: transcript.length),
      composing: TextRange.empty,
    );
    _focus.requestFocus();
  }

  void _ensurePlaying() {
    if (_busy) throw CafeDebugReject('正在回合中');
    if (_resolved) throw CafeDebugReject('这一场已经结束');
    if (_turn == null || _session == null) {
      throw CafeDebugReject(_error ?? '场面还没准备好');
    }
  }

  _Choice _matchChoice(List<_Choice> choices, CafeDebugCommand command) {
    final id = command.id;
    if (id != null && id.isNotEmpty) {
      for (final choice in choices) {
        if (choice.id == id) return choice;
      }
      throw CafeDebugReject('没有这个选项');
    }
    final index = command.index;
    if (index != null) {
      if (index < 1 || index > choices.length) {
        throw CafeDebugReject('没有这个选项');
      }
      return choices[index - 1];
    }
    final wanted = command.text?.trim();
    if (wanted != null && wanted.isNotEmpty) {
      for (final choice in choices) {
        if (choice.text == wanted) return choice;
      }
      throw CafeDebugReject('没有这个选项');
    }
    throw CafeDebugReject('choice 需要 id、index 或 text');
  }

  Future<void> _performDebug(CafeDebugCommand command) async {
    switch (command.action) {
      case 'choice':
        await _debugChoice(command);
      case 'type':
        await _debugType(command.text);
      case 'number':
        await _debugNumber(command);
      case 'voice':
        await _debugVoice();
      case 'restart':
        await _debugRestart();
      default:
        throw CafeDebugReject('未知动作 ${command.action}');
    }
    if (!mounted) throw CafeDebugReject('场面已经关掉');
  }

  Future<void> _debugChoice(CafeDebugCommand command) async {
    _ensurePlaying();
    final choice = _matchChoice(_choices(_turn!), command);
    await _submit(choice.text);
  }

  Future<void> _debugType(String? text) async {
    _ensurePlaying();
    if (text == null || text.trim().isEmpty) {
      throw CafeDebugReject('输入是空的');
    }
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange.empty,
    );
    await _sendTyped();
  }

  Future<void> _debugNumber(CafeDebugCommand command) async {
    final number = command.number;
    if (number == null) throw CafeDebugReject('number 需要 n');
    await _debugType('$number');
  }

  Future<void> _debugVoice() async {
    _ensurePlaying();
    await _voiceDown();
    if (!_holding) throw CafeDebugReject('语音没有按下');
    _voiceUp();
  }

  Future<void> _debugRestart() async {
    if (_busy) throw CafeDebugReject('正在回合中');
    await _restart();
  }

  @override
  Widget build(BuildContext context) {
    final turn = _turn;
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _stage(turn),
          SafeArea(
            child: Stack(
              children: [
                Positioned(
                  left: 12,
                  top: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          color: _dialogueColor,
                          borderRadius: BorderRadius.all(Radius.circular(8)),
                        ),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text('星猫咖馆', key: Key('cafe-place')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _visualsToggle(),
                    ],
                  ),
                ),
                Positioned(right: 12, top: 8, child: _translationModeBar()),
                Positioned(left: 12, top: 48, child: _memoirButton()),
                if (turn == null)
                  Center(child: _pending())
                else
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: _dialogue(turn),
                  ),
                if (_memoirOpen) _memoirPanel(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _memoirButton() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _dialogueColor,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: TextButton(
        key: const Key('cafe-memoir'),
        onPressed: () => setState(() => _memoirOpen = true),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: const Color(0xFFF7F1E6),
        ),
        child: const Text('回忆录'),
      ),
    );
  }

  Widget _memoirPanel() {
    final entries = _memoir.entries;
    return Material(
      key: const Key('cafe-memoir-panel'),
      color: const Color(0xCC000000),
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 360),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Material(
                color: const Color(0xF2101820),
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '回忆录',
                              key: Key('cafe-memoir-title'),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            key: const Key('cafe-memoir-close'),
                            onPressed: () =>
                                setState(() => _memoirOpen = false),
                            child: const Text('返回'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        key: const Key('cafe-memoir-list'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var index = 0; index < entries.length; index++)
                              Padding(
                                key: Key('cafe-memoir-entry-$index'),
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entries[index].displayText,
                                      key: Key('cafe-memoir-text-$index'),
                                    ),
                                    Text(
                                      entries[index].originalLang,
                                      key: Key('cafe-memoir-lang-$index'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFFA8B0B4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _visualsToggle() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: _dialogueColor,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: TextButton(
        key: const Key('cafe-visuals-toggle'),
        onPressed: () => setState(() => _visualsVisible = !_visualsVisible),
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: const Color(0xFFF7F1E6),
        ),
        child: Text(_visualsVisible ? '关闭画面' : '打开画面'),
      ),
    );
  }

  Widget _stage(PlayedTurn? turn) {
    if (!_visualsVisible) {
      return const ColoredBox(key: Key('cafe-stage'), color: Color(0xFF000000));
    }
    final expression = turn == null ? 'smile' : _spriteExpression(turn);
    return Stack(
      key: const Key('cafe-stage'),
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/placeholder/bg_cafe_1920x1080.webp',
          key: const Key('cafe-background'),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: FractionallySizedBox(
            heightFactor: 0.98,
            child: Image.asset(
              'assets/placeholder/mika_$expression.png',
              key: const Key('cafe-sprite'),
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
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
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(key: Key('cafe-loading')),
        SizedBox(height: 12),
        Text('正在开场…'),
      ],
    );
  }

  Widget _dialogue(PlayedTurn turn) {
    final choices = _choices(turn);
    final latest = _history.isEmpty ? null : _history.last;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.58,
        ),
        child: Material(
          key: const Key('cafe-dialogue'),
          color: _dialogueColor,
          elevation: 0,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            key: const Key('cafe-log'),
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      'Mika',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      key: const Key('cafe-sound'),
                      onPressed: () => unawaited(_audio.playAdvance()),
                      child: const Text('播放提示音'),
                    ),
                  ],
                ),
                for (var i = 0; i < _history.length; i++)
                  ..._beatTiles(
                    _history[i],
                    beatIndex: i,
                    latest: identical(_history[i], latest),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_error!, key: const Key('cafe-error')),
                  ),
                if (_resolved) ...[
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('这一场到这里。', key: Key('cafe-done')),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton(
                      key: const Key('cafe-restart'),
                      onPressed: _restart,
                      child: const Text('再开一局'),
                    ),
                  ),
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '建议：${_modeLabel(turn)}。打字、选字、按住说话都可以。',
                      key: const Key('cafe-mode'),
                    ),
                  ),
                  if (choices.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final choice in choices)
                            OutlinedButton(
                              key: Key('cafe-choice-${choice.id}'),
                              onPressed: _busy
                                  ? null
                                  : () => _submit(choice.text),
                              child: Text(choice.text),
                            ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('cafe-field'),
                            controller: _controller,
                            focusNode: _focus,
                            enabled: !_busy,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) {
                              unawaited(_sendTyped());
                            },
                            decoration: const InputDecoration(
                              hintText: '打字，或输入选项序号',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('cafe-send'),
                          onPressed: _busy
                              ? null
                              : () {
                                  unawaited(_sendTyped());
                                },
                          child: const Text('发送'),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 8),
                    child: Listener(
                      key: const Key('cafe-voice'),
                      onPointerDown: _micGranted
                          ? (_) {
                              unawaited(_voiceDown());
                            }
                          : null,
                      onPointerUp: _micGranted ? (_) => _voiceUp() : null,
                      onPointerCancel: _micGranted ? (_) => _voiceUp() : null,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: !_micGranted
                              ? const Color(0xFF3A4548)
                              : _holding
                              ? const Color(0xFF8C3A3A)
                              : const Color(0xFF245C66),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(8),
                          ),
                        ),
                        child: SizedBox(
                          height: 44,
                          child: Center(
                            child: Text(
                              !_micGranted
                                  ? '按住说话（已停用）'
                                  : _holding
                                  ? '松开填入'
                                  : '按住说话（mock）',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Text(
                      !_micGranted
                          ? kMockMicDeniedNote
                          : _voiceStatus ??
                                '语音不使用麦克风，也不做识别。松开后把 mock 文本填进输入框，改完再发送。',
                      key: Key(
                        !_micGranted
                            ? 'cafe-mic-denied'
                            : _voiceStatus == null
                            ? 'cafe-voice-note'
                            : 'cafe-voice-status',
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _translationModeBar() {
    return DecoratedBox(
      key: const Key('cafe-translation-mode'),
      decoration: const BoxDecoration(
        color: _dialogueColor,
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text('译文', style: TextStyle(fontSize: 12)),
            ),
            _translationModeChip(
              CafeTranslationMode.always,
              '常开',
              const Key('cafe-translation-always'),
            ),
            _translationModeChip(
              CafeTranslationMode.off,
              '不开',
              const Key('cafe-translation-off'),
            ),
            _translationModeChip(
              CafeTranslationMode.hold,
              '长按',
              const Key('cafe-translation-hold'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _translationModeChip(CafeTranslationMode mode, String label, Key key) {
    final selected = _translationMode == mode;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: TextButton(
        key: key,
        onPressed: () {
          setState(() {
            _translationMode = mode;
            _heldLineKey = null;
          });
        },
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: selected
              ? const Color(0xFFF7F1E6)
              : const Color(0xFFC9D0D4),
          backgroundColor: selected
              ? const Color(0xFF245C66)
              : const Color(0x00000000),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  List<Widget> _beatTiles(
    PlayedTurn beat, {
    required int beatIndex,
    required bool latest,
  }) {
    final style = TextStyle(
      fontSize: latest ? 18 : 14,
      height: 1.35,
      color: latest ? const Color(0xFFF7F1E6) : const Color(0xFFC9D0D4),
    );
    final translationStyle = TextStyle(
      fontSize: latest ? 14 : 12,
      height: 1.35,
      color: latest ? const Color(0xFFD7CBB8) : const Color(0xFFA8B0B4),
    );
    final tiles = <Widget>[];
    if (beat.playerInput.isNotEmpty) {
      tiles.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('你：${beat.playerInput}', style: style),
        ),
      );
    }
    final lines = _lines(beat);
    for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
      tiles.add(
        _dialogueLine(
          lines[lineIndex],
          beatIndex: beatIndex,
          lineIndex: lineIndex,
          style: style,
          translationStyle: translationStyle,
        ),
      );
    }
    return tiles;
  }

  Widget _dialogueLine(
    _Line line, {
    required int beatIndex,
    required int lineIndex,
    required TextStyle style,
    required TextStyle translationStyle,
  }) {
    final lineKey = '$beatIndex-$lineIndex-${line.lineId}';
    final translation = line.translation;
    final showTranslation =
        translation != null &&
        (_translationMode == CafeTranslationMode.always ||
            (_translationMode == CafeTranslationMode.hold &&
                _heldLineKey == lineKey));
    final body = Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        key: Key('cafe-line-$lineKey'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Mika：${line.text}', style: style),
          if (showTranslation)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                translation,
                key: Key('cafe-line-translation-$lineKey'),
                style: translationStyle,
              ),
            ),
        ],
      ),
    );
    if (translation == null || _translationMode != CafeTranslationMode.hold) {
      return body;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => setState(() => _heldLineKey = lineKey),
      onLongPressEnd: (_) => setState(() => _heldLineKey = null),
      onLongPressCancel: () => setState(() => _heldLineKey = null),
      child: body,
    );
  }
}

class _CafeDebugTarget implements CafeDebugTarget {
  _CafeDebugTarget(this._state);

  final _CafeOpeningPageState _state;

  @override
  Future<void> perform(CafeDebugCommand command) {
    return _state._performDebug(command);
  }
}

class _Line {
  const _Line(
    this.expression,
    this.text,
    this.lineId,
    this.translation,
    this.lang,
  );

  final String expression;
  final String text;
  final String lineId;
  final String? translation;
  final String lang;
}

class _Choice {
  const _Choice(this.id, this.text, this.lang);

  final String id;
  final String text;
  final String lang;
}
