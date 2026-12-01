# lingo_core

语遇的叙事内核，纯 Dart，不依赖 Flutter。这里是命令行文字版的回合循环：组装提示词、经调用方请求模型、按 `packages/lingo_protocol/schema` 里的 JSON Schema 校验输出，并把整场写成可重放的 JSONL。

默认模型是离线 mock。OpenAI 兼容协议的实现在 `lib/openai_provider.dart`，只在调用方传入 `base_url`、`api_key` 和 `model` 时才会发 HTTP 请求。本包不读取仓库里的密钥。

## 运行

在仓库根目录：

```bash
dart pub get
dart run lingo_core:lingo play
dart run lingo_core:lingo replay logs/cafe-opening.jsonl
dart run lingo_core:lingo rerun logs/cafe-opening.jsonl
```

`play` 的默认日志路径是仓库下的 `logs/cafe-opening.jsonl`。该目录已忽略，不要把会话日志提交进仓库。

咖馆开局可以这样走完：先看 Mika 的开场，然后依次输入 `An iced latte, please.`、`No sugar, please.`、`Thanks.`。输入选项序号等同于选择对应选项的文本。

## 接口

- `lib/src/provider/model_provider.dart`：`ModelProvider`、流式 `LlmChunk`
- `lib/src/provider/mock_provider.dart`：离线 mock
- `lib/openai_provider.dart`：OpenAI 兼容的 chat completions 流式实现
- `lib/src/orchestration/model_caller.dart`：剧情模型调用的唯一入口，以及以后把任务交给服务端 worker 的分界
- `lib/src/task_type.dart`：common 里的 `task_type`
- `lib/src/schema/schema_catalog.dart`：按 schema 文件校验 `turn_output` 与 `turn_analysis`

提示词在仓库的 `prompts/`，由 `prompts/manifest.json` 登记。`prompt_id` 与 `prompt_version` 是两个字段。
