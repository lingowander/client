# 语遇 Lingowander 客户端

语遇是一款人工智能情景对话语言学习游戏，形式接近视觉小说，界面与文案以中文为先。玩家可以不登录、在本机游玩，也可以使用自己的模型密钥，或在登录后走官方模型与云同步。叙事规则放在纯 Dart 内核里，三种路径共用同一套故事引擎。

本仓库目前是工程骨架加上一个命令行文字回合：有可以编译的 Flutter 应用、纯 Dart 的 `lingo_core` 回合循环、`lingo_protocol` 的 JSON Schema 与生成类型、评测用例模板、属性测试骨架，以及格式检查、静态分析和测试的持续集成。界面、存档和真实模型接入还没有做。

## English summary

Lingowander (语遇) is a Chinese-first, visual-novel style language-learning game built around AI scenario dialogue. This repository is the GPL-3.0 client. The Flutter app lives in `app/`. The pure-Dart package `packages/lingo_core` runs a text turn loop. API and model-output contracts live in `packages/lingo_protocol`. A separate private server repository (Go) will host the official model gateway, metering, sync, and accounts. The app UI is still a placeholder. The cafe-opening CLI defaults to an offline mock and does not call a model vendor. Debug builds also accept cafe input on `127.0.0.1`; release builds do not listen. Drive the scene through that channel, then judge the picture from a screenshot.

## 仓库布局

Flutter 应用在 `app/`，不在仓库根目录。根目录的 `pubspec.yaml` 是 Dart pub workspace，成员是应用和三个纯 Dart 包。组织标识为 `com.lingowander`（Android 应用 id 与 iOS bundle id 为 `com.lingowander.lingowander`）。

```text
.
├── app/                          Flutter 应用（Android、iOS，以及 Web 与桌面骨架）
│   └── lib/
│       ├── main.dart             占位首页
│       ├── core/                 应用层基础设施占位（不是叙事内核）
│       └── features/
│           ├── story/            叙事与视觉小说界面
│           ├── input/            语音、打字、选字
│           ├── settings/         设置
│           ├── save_sync/        本地存档与云同步
│           └── byok/             自带密钥
├── packages/
│   ├── lingo_core/               叙事内核，纯 Dart，无 Flutter 依赖
│   ├── lingo_protocol/           API / LLM 契约与 JSON Schema
│   └── lingo_testkit/            属性测试骨架与参考实现，不是产品逻辑
├── prompts/                      提示词与 manifest
├── evals/                        评测用例 v0 与确定性断言约定
├── docs/                         文档（空）
├── assets/                       素材（空，许可与代码分开）
└── .github/workflows/            ci.yml 与 evals.yml
```

`app/lib/core` 预留给路由、依赖装配等应用层代码。故事引擎在 `packages/lingo_core`，不要把叙事逻辑写进 `app/lib/core`。

`packages/lingo_protocol` 以后放置 OpenAPI 生成的 Dart 客户端和 JSON Schema。服务端实现不在本仓库。

上述功能目录里现在只有说明文件，没有业务代码。

## 运行与测试

需要 [Flutter](https://docs.flutter.dev/install) 3.50.0（Dart 3.14.0，与 `app/.metadata` 和持续集成一致）。在仓库根目录：

```bash
dart pub get
cd app
flutter run
```

检查（与持续集成相同）：

```bash
dart format --output=none --set-exit-if-changed .
cd app && flutter analyze && flutter test
cd packages/lingo_core && dart analyze && dart test
cd packages/lingo_protocol && dart analyze && dart test
cd packages/lingo_testkit && dart analyze && dart test
```

上面的 `cd` 从仓库根目录算起。应用使用 `flutter_lints`，纯 Dart 包使用 `lints`。评测用例的 schema 校验在 `.github/workflows/evals.yml`，不在上面这条主检查里。持续集成还会构建 Android debug APK 和 Linux 桌面调试包。

## 命令行回合（咖馆开局）

`packages/lingo_core` 可以在不启动 Flutter 的情况下走完一场文字版「咖馆开局」。默认使用离线 mock，不访问网络，仓库里也没有密钥。模型输出按 `packages/lingo_protocol/schema` 的 JSON Schema 校验。

```bash
dart pub get
dart run lingo_core:lingo play --log logs/cafe-opening.jsonl
```

示例输入（也可以输入选项序号）：

```text
An iced latte, please.
No sugar, please.
Thanks.
```

重放同一份日志（不调用模型）：

```bash
dart run lingo_core:lingo replay logs/cafe-opening.jsonl
```

用 mock 按日志里的输入再跑一遍，并核对是否一致：

```bash
dart run lingo_core:lingo rerun logs/cafe-opening.jsonl --log logs/cafe-opening-rerun.jsonl
```

## 调试输入（仅 debug 构建）

macOS 调试包在本机环回地址上接收测试脚本的输入，交给和界面相同的处理：点选、打字后发送、输入选项序号后发送、按住 mock 语音、再开一局。Debug 构建才会监听。Release 构建不调用这段启动代码，Release 沙盒也没有 `com.apple.security.network.server`。Profile 不监听。

返回值只说明这次输入有没有交到那些控件上，不包含对白、选项或场面是否结束。调用返回之后，截图看游戏画面。

默认是 `POST http://127.0.0.1:8765/input`。写 `127.0.0.1`，不要写 `localhost`（可能走到 IPv6；若系统允许，调试包也会听 `::1` 的同一端口）。端口用环境变量 `LINGOWANDER_DEBUG_PORT` 覆盖，`0` 表示由系统分配。进程在调试控制台打印实际地址。若写得出临时目录，同一地址也会出现在 `$TMPDIR/lingowander-cafe-debug.json`（可用 `LINGOWANDER_DEBUG_FILE` 指定路径）。沙盒若拒绝写文件，用控制台里的地址。

等画面已经打开再发。上一条返回后再发下一条。返回后再截图。

```bash
curl -s -X POST http://127.0.0.1:8765/input \
  -H 'Content-Type: application/json' \
  -d '{"action":"choice","index":1}'

curl -s -X POST http://127.0.0.1:8765/input \
  -H 'Content-Type: application/json' \
  -d '{"action":"choice","id":"c1"}'

curl -s -X POST http://127.0.0.1:8765/input \
  -H 'Content-Type: application/json' \
  -d '{"action":"type","text":"Thanks."}'

curl -s -X POST http://127.0.0.1:8765/input \
  -H 'Content-Type: application/json' \
  -d '{"action":"number","n":1}'

curl -s -X POST http://127.0.0.1:8765/input \
  -H 'Content-Type: application/json' \
  -d '{"action":"voice"}'

curl -s -X POST http://127.0.0.1:8765/input \
  -H 'Content-Type: application/json' \
  -d '{"action":"restart"}'
```

| action | 字段 | 交给哪个控件 |
| --- | --- | --- |
| `choice` | `index`（从 1 起）、`id`、`text` 至少一个。同时给出时优先 `id`，然后 `index`，然后 `text` | 点当前那一颗选项按钮 |
| `type` | `text` | 写入输入框，再按发送。普通句子走这里 |
| `number` | `n`（也接受 `number`） | 把这个序号写进输入框，再按发送。和亲手输入 `1` 再发送是同一条路 |
| `voice` | 无 | 按下再松开「按住说话（mock）」 |
| `restart` | 无 | 「再开一局」。场面进行中、且当前没有回合在跑时，也可以重置 |

成功时 HTTP 200，正文是 `{"ok":true,"action":"choice"}` 这种确认。场面还没打开、正在回合中、没有这个选项、或空输入时，HTTP 409，`ok` 为 false，并带 `error`。正文不是场面描述。看画面用截图。

## 配套服务端

官方模型网关、计量、同步、账号与防刷放在配套的**私有**服务端仓库，使用 Go，与本仓库分开。本仓库不包含服务端代码，也不包含服务器地址或密钥。

## 许可证

本仓库以 GNU General Public License v3.0 授权，完整文本见 [LICENSE](LICENSE)。

SPDX-License-Identifier: GPL-3.0-only

标识 `GPL-3.0-only` 表示仅适用第 3 版，不自动包含「或任何后续版本」。Flutter 与 Dart SDK 为 BSD-3-Clause，可以并入以 GPL-3.0 发布的客户端。在贡献者协议（CLA）或开发者来源证书（DCO）确定之前，不接受外部拉取请求，见 [CONTRIBUTING.md](CONTRIBUTING.md)。
