// SPDX-License-Identifier: GPL-3.0-only

import 'dart:convert';
import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:test/test.dart';

void main() {
  test('cli play, replay, and rerun agree', () async {
    final root = findRepoRoot();
    final temp = Directory.systemTemp.createTempSync('lingo-cli');
    final logFile = File('${temp.path}/cafe.jsonl');
    final play = await _run(root, [
      'run',
      'lingo_core:lingo',
      'play',
      '--seed',
      '1',
      '--chunk-size',
      '8',
      '--log',
      logFile.path,
    ], stdinText: 'An iced latte, please.\nNo sugar, please.\nThanks.\n');
    expect(play.exitCode, 0, reason: play.stderr);
    expect(play.stdout, contains('Mika [smile]:'));
    expect(play.stdout, contains('这一场到这里。'));

    final replay = await _run(root, [
      'run',
      'lingo_core:lingo',
      'replay',
      logFile.path,
    ]);
    expect(replay.exitCode, 0, reason: replay.stderr);
    expect(replay.stdout, contains('Mika [smile]:'));
    expect(replay.stdout, contains('You: An iced latte, please.'));
    expect(replay.stdout, contains('The poster by the door is gone.'));
    expect(replay.stdout, contains('这一场到这里。'));

    final rerunFile = File('${temp.path}/rerun.jsonl');
    final rerun = await _run(root, [
      'run',
      'lingo_core:lingo',
      'rerun',
      logFile.path,
      '--log',
      rerunFile.path,
    ]);
    expect(rerun.exitCode, 0, reason: rerun.stderr);
    expect(rerun.stdout, contains('一致'));
    expect(rerunFile.readAsStringSync(), logFile.readAsStringSync());
  }, timeout: const Timeout(Duration(minutes: 3)));
}

Future<_Output> _run(
  Directory root,
  List<String> args, {
  String? stdinText,
}) async {
  final process = await Process.start(
    Platform.resolvedExecutable,
    args,
    workingDirectory: root.path,
  );
  if (stdinText != null) {
    process.stdin.write(stdinText);
  }
  await process.stdin.close();
  final stdoutText = await process.stdout.transform(utf8.decoder).join();
  final stderrText = await process.stderr.transform(utf8.decoder).join();
  final exitCode = await process.exitCode;
  return _Output(exitCode, stdoutText, stderrText);
}

class _Output {
  const _Output(this.exitCode, this.stdout, this.stderr);

  final int exitCode;
  final String stdout;
  final String stderr;
}
