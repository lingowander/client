# 语遇 Lingowander 客户端

语遇是一款人工智能情景对话语言学习游戏，形式接近视觉小说，界面与文案以中文为先。玩家可以不登录、在本机游玩，也可以使用自己的模型密钥，或在登录后走官方模型与云同步。叙事规则放在纯 Dart 内核里，三种路径共用同一套故事引擎。

本仓库目前是工程骨架加上一个命令行文字回合：有可以编译的 Flutter 应用、纯 Dart 的 `lingo_core` 回合循环、`lingo_protocol` 的 JSON Schema 与生成类型、评测用例模板、属性测试骨架，以及格式检查、静态分析和测试的持续集成。界面、存档和真实模型接入还没有做。

## English summary

Lingowander (语遇) is a Chinese-first, visual-novel style language-learning game built around AI scenario dialogue. This repository is the GPL-3.0 client. The Flutter app lives in `app/`. The pure-Dart package `packages/lingo_core` runs a text turn loop. API and model-output contracts live in `packages/lingo_protocol`. A separate private server repository (Go) will host the official model gateway, metering, sync, and accounts. The app UI is still a placeholder. The cafe-opening CLI defaults to an offline mock and does not call a model vendor.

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

## 配套服务端

官方模型网关、计量、同步、账号与防刷放在配套的**私有**服务端仓库，使用 Go，与本仓库分开。本仓库不包含服务端代码，也不包含服务器地址或密钥。

## 许可证

本仓库以 GNU General Public License v3.0 授权，完整文本见 [LICENSE](LICENSE)。

SPDX-License-Identifier: GPL-3.0-only

标识 `GPL-3.0-only` 表示仅适用第 3 版，不自动包含「或任何后续版本」。Flutter 与 Dart SDK 为 BSD-3-Clause，可以并入以 GPL-3.0 发布的客户端。在贡献者协议（CLA）或开发者来源证书（DCO）确定之前，不接受外部拉取请求，见 [CONTRIBUTING.md](CONTRIBUTING.md)。
