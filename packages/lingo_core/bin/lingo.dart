// SPDX-License-Identifier: GPL-3.0-only

import 'dart:io';

import 'package:lingo_core/lingo_core.dart';
import 'package:lingo_core/openai_provider.dart';

Future<void> main(List<String> argv) async {
  try {
    final args = _Args.parse(argv);
    if (args.help || args.command.isEmpty) {
      stdout.write(_usage);
      return;
    }
    switch (args.command) {
      case 'play':
        await _play(args);
      case 'replay':
        await _replay(args);
      case 'rerun':
        await _rerun(args);
      default:
        stderr.writeln('未知命令：${args.command}');
        stdout.write(_usage);
        exitCode = 1;
    }
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } on SchemaValidationException catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

Future<void> _play(_Args args) async {
  final root = findRepoRoot();
  final logFile = File(
    args.logPath ?? joinPath(root.path, const ['logs', 'cafe-opening.jsonl']),
  );
  final CafeSession session;
  OpenAiCompatibleProvider? remote;
  if (args.provider == 'mock') {
    session = CafeSession.mock(
      repoRoot: root,
      logFile: logFile,
      seed: args.seed,
      chunkSize: args.chunkSize,
    );
  } else if (args.provider == 'openai') {
    final baseUrl = args.baseUrl;
    final model = args.model;
    final apiKey = Platform.environment['LINGO_API_KEY'];
    if (baseUrl == null || model == null) {
      throw FormatException('openai 需要 --base-url 和 --model');
    }
    if (apiKey == null || apiKey.isEmpty) {
      throw FormatException('openai 需要环境变量 LINGO_API_KEY，仓库里不存放密钥');
    }
    remote = OpenAiCompatibleProvider(
      baseUrl: Uri.parse(baseUrl),
      apiKey: apiKey,
      model: model,
    );
    final prompts = PromptManifest.load(
      Directory(joinPath(root.path, const ['prompts'])),
    );
    session = CafeSession(
      provider: remote,
      schemas: SchemaCatalog.fromDirectory(
        Directory(
          joinPath(root.path, const ['packages', 'lingo_protocol', 'schema']),
        ),
      ),
      turnPrompt: prompts.require('turn', '0.1.0'),
      analysisPrompt: prompts.require('turn_analysis', '0.1.0'),
      ids: TurnIds(args.seed),
      log: SessionLog(logFile),
      chunkSize: args.chunkSize,
      providerName: remote.name,
      seed: args.seed,
    );
  } else {
    throw FormatException('未知 provider：${args.provider}');
  }

  try {
    stdout.writeln('星猫咖馆。Mika 在柜台后面。');
    stdout.writeln();
    var played = await session.open();
    _printTurn(played);
    while (!played.resolved) {
      stdout.write('> ');
      final raw = stdin.readLineSync();
      if (raw == null) {
        await session.finish('incomplete');
        stderr.writeln('输入结束，这一场还没有收束。');
        exitCode = 1;
        return;
      }
      final input = interpretPlayerInput(raw, played.output);
      played = await session.submit(input);
      stdout
        ..writeln()
        ..writeln('You: $input')
        ..writeln();
      _printTurn(played);
    }
    stdout
      ..writeln()
      ..writeln('这一场到这里。')
      ..writeln('日志：${logFile.path}');
    await session.finish('resolved');
  } finally {
    await session.close();
    remote?.close();
  }
}

void _printTurn(PlayedTurn played) {
  stdout.writeln(played.display);
}

Future<void> _replay(_Args args) async {
  final path = args.positional;
  if (path == null) {
    throw FormatException('replay 需要日志路径');
  }
  final file = File(path);
  if (!file.existsSync()) {
    throw FormatException('日志不存在：$path');
  }
  stdout.write(replayTranscript(file.readAsStringSync()));
}

Future<void> _rerun(_Args args) async {
  final path = args.positional;
  if (path == null) {
    throw FormatException('rerun 需要日志路径');
  }
  final source = File(path);
  if (!source.existsSync()) {
    throw FormatException('日志不存在：$path');
  }
  final destination = File(args.logPath ?? '${source.path}.rerun.jsonl');
  await rerunCafeLog(
    source: source,
    destination: destination,
    repoRoot: findRepoRoot(),
  );
  final same = source.readAsStringSync() == destination.readAsStringSync();
  stdout.writeln(same ? '重跑结果与原日志一致。' : '重跑结果与原日志不一致。');
  stdout.writeln('日志：${destination.path}');
  if (!same) exitCode = 1;
}

const _usage = '''
用法：
  dart run lingo_core:lingo play [--seed 1] [--chunk-size 24] [--log 路径]
      [--provider mock|openai] [--base-url URL] [--model 名称]
  dart run lingo_core:lingo replay 日志.jsonl
  dart run lingo_core:lingo rerun 日志.jsonl [--log 新日志.jsonl]

play 默认使用离线 mock，不访问网络。openai 只在显式指定 --base-url 和 --model，
并且环境变量 LINGO_API_KEY 有值时才会发请求。

咖馆开局示例输入（也可以输入选项序号）：
  An iced latte, please.
  No sugar, please.
  Thanks.

replay 只读取日志，不调用模型。rerun 用日志里的输入、种子和分块大小再跑一遍 mock。
''';

class _Args {
  _Args({
    required this.command,
    required this.help,
    required this.seed,
    required this.chunkSize,
    required this.provider,
    this.logPath,
    this.baseUrl,
    this.model,
    this.positional,
  });

  final String command;
  final bool help;
  final int seed;
  final int chunkSize;
  final String provider;
  final String? logPath;
  final String? baseUrl;
  final String? model;
  final String? positional;

  static _Args parse(List<String> argv) {
    var help = false;
    var seed = CafeSession.defaultSeed;
    var chunkSize = 24;
    var provider = 'mock';
    String? logPath;
    String? baseUrl;
    String? model;
    final rest = <String>[];
    for (var i = 0; i < argv.length; i++) {
      final arg = argv[i];
      String take() {
        if (i + 1 >= argv.length) {
          throw FormatException('缺少 $arg 的参数');
        }
        i += 1;
        return argv[i];
      }

      switch (arg) {
        case '--help':
        case '-h':
          help = true;
        case '--seed':
          seed = int.parse(take());
        case '--chunk-size':
          chunkSize = int.parse(take());
        case '--log':
          logPath = take();
        case '--provider':
          provider = take();
        case '--base-url':
          baseUrl = take();
        case '--model':
          model = take();
        default:
          if (arg.startsWith('-')) {
            throw FormatException('未知选项 $arg');
          }
          rest.add(arg);
      }
    }
    if (chunkSize < 1) {
      throw FormatException('--chunk-size 必须是正整数');
    }
    return _Args(
      command: rest.isEmpty ? '' : rest.first,
      help: help,
      seed: seed,
      chunkSize: chunkSize,
      provider: provider,
      logPath: logPath,
      baseUrl: baseUrl,
      model: model,
      positional: rest.length >= 2 ? rest[1] : null,
    );
  }
}
