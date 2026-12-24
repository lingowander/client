# W1-06 Flutter 技术可行性三关验证

> 以下为临时基线，待 lucas 确认。

本报告只记录云端能跑的 widget / 单元测试。录屏、真机输入法和低配机帧率没有测，见文末遗留项。失败的判据会标成未通过；这次云端测试没有未通过项。没有改用其他引擎。

验证命令（Flutter 3.50.0 / Dart 3.14.0）：

```bash
cd spikes/w1_06_gates
flutter test
```

2026-12-01 在本环境一次跑完：**11 项测试全部通过**。`flutter analyze` 无问题。这个包不在根目录 pub workspace 里，根目录 `dart pub get` 与 `dart format` 不因它失败。根 CI 的 `w1-06-gates` 作业会执行这里的 `flutter analyze` 与 `flutter test`。

占位图是仓库脚本生成的渐变加噪点纹理，不是纯色，也没有第三方图片或字体。帧率测试若要做，必须用这套图，不能换成纯色。

## 临时基线

- 低配机：Android 8.0（API 26）、3GB 内存、千元机 SoC（骁龙 4xx / Helio G35 级）；iOS 15、iPhone 8。
- 帧率：中端机及桌面 60fps。低配机在图层淡入期间持续 ≥30fps，P90 帧时间（build+raster）≤33ms，掉帧率 <5%。
- 内存：低配机峰值 <400MB。冷启动：低配机 <3s 到首屏。
- 音频：按下到开始录音 <200ms；首块数据到达到开始发声 <300ms；句间空隙 <150ms，且无爆音。
- 输入法：组词过程中收到流式对白不丢字、候选框不闪退、焦点不丢；发送后输入框状态正确。

## 依赖与许可证

spike 没有接入录音插件或闭源 SDK，音频是本地 PCM mock。

| 依赖 | 版本 | 许可证 | 角色 |
| --- | --- | --- | --- |
| Flutter SDK / Dart SDK | 3.50.0 / 3.14.0 | BSD-3-Clause | 框架 |
| material_ui | 1.12.0 | BSD-3-Clause | 直接依赖 |
| flutter_test | SDK | BSD-3-Clause | 开发依赖 |
| flutter_lints | 6.0.0 | BSD-3-Clause | 开发依赖 |
| cupertino_ui、collection、characters、intl、meta、vector_math、lints | 锁文件 | BSD-3-Clause | 传递依赖 |
| material_color_utilities | 0.13.0 | Apache-2.0 | 传递依赖 |

没有 MPL-2.0 或闭源依赖。生成图片时用的 Pillow 10.2.0（HPND）和 NumPy 1.26.4（BSD-3-Clause）只在开发机上编码像素，不进入应用，也没有用它们的字体。

## 第一关 · 中文输入法组合态与打字机

**云端：通过。真机输入法：待真机验证。**

打字机按字素推进（含中英混排、emoji、ZWJ 家庭符），可点对话框跳过，可 1x/2x/4x。对白的每一步都 `setState` 重建输入框所在的页面，但 `TextEditingController` 和控件身份保持不变。

证据：`test/gate1_ime_test.dart`。组字值 `nihao`（composing 0–5）在 800ms 打字机刷新后文本、组合区间和焦点都还在；`TextInput.setClient` / `clearClient` 没有再次出现，所以候选框不该被连接重建关掉；光标全局坐标移动小于 1.5px。发送 `你好abc`（其中 `abc` 仍在组合）后，发出的内容是整段文本，输入框被清空，组合区间结束，焦点还在。

风险：widget 测试模拟的是引擎的 `TextInput` 消息，不是系统候选窗。国行输入法、iOS 手写和桌面拼音仍可能在光标矩形或重建时闪退。

## 第二关 · 录音与流式播放（mock）

**云端 mock：通过。真实麦克风、真实出声和听感：待真机验证。**

没有调用语音或模型服务。`MockMic` 在 24ms 后进入录音，松开后生成这段时间的 24kHz PCM。流式 TTS 用本地计划模拟：首块在 t=0 到达，缓冲 40ms 后开声，三句各 480ms，每 320ms 推下一句。

证据：`test/mock_audio_test.dart`。

| 检查 | 结果 | 基线 |
| --- | --- | --- |
| 按下到开始录音 | 24ms，通过 | <200ms |
| 首块到开始发声 | 40ms，通过 | <300ms |
| 按时到达的句间空隙 | 0ms，通过 | <150ms |
| 故意晚到（700ms 推下一句） | 空隙 180ms，判据标未通过 | <150ms |
| 连续相位正弦 | 无爆音 | 采样跳变 <6000 |
| 相位硬切 | 能检出爆音 | 同上 |

晚到用例说明判据不是写死的“永远通过”。按住按钮的 widget 测试会显示 `pass:true`。

风险：这些时间是 mock 时钟，不是声卡、权限弹窗或 AudioTrack/AVAudioEngine 的延迟。数字域的爆音检测也代替不了耳机听感。

## 第三关 · 图层淡入

**云端图层与素材：通过。帧率、内存、冷启动：待真机验证。**

舞台用的是主档占位图：背景 `1920×1080` WebP（质量 85），立绘 `720×1040` RGBA PNG，`FilterQuality.medium`。画面上同时有背景、两张 mika（不同表情）和一张 protagonist，对话框用 Flutter 默认字体写地点和表情。切换时新旧背景交叉淡入 400ms。

证据：`test/gate3_stage_test.dart`。cafe 主档标准差大于 12，不是纯色；mika 立绘同时有透明、半透明羽化和不透明像素。淡入过程中 `bg-from` 与 `bg-to` 同时在树上，动画结束后标签变为 `street · mika smile`。低配档 `1280×720` 与 `480×694` 只做了尺寸检查，没有拿来冒充低配机帧率。

本次没有跑 profile，也没有报帧时间。不能把“widget 测过淡入”写成 60fps 或 30fps 通过。

## 占位图

自动生成，图片许可是「待定，等 D-17」。脚本 `tool/gen_placeholders.py` 为 GPL-3.0-only。

```bash
python3 -m pip install -r tool/requirements.txt
python3 tool/gen_placeholders.py
```

种子 **20261118**。纹理是色块，避免逐像素噪点把 PNG 撑大。6 张 WebP 和 24 张 PNG 的字节数在 `assets/placeholder/manifest.json`。换成别的素材后应重跑第三关测试。

## 遗留项

下面各项本环境没有做。通过线是上面的临时基线。

1. **录屏。** 在桌面或真机上打开 `spikes/w1_06_gates`，依次走输入法打字机、按住录音、图层切换。确认打字机可跳过、录音按钮有按下/松开、背景和立绘是噪点图而不是纯色。
2. **输入法，每项都在组词未提交时让对白逐字刷新，再点发送。**
   - iOS 15 / iPhone 8：系统拼音，以及系统手写。
   - Android 8.0、3GB、骁龙 4xx 或 Helio G35 级：搜狗、讯飞、百度、Gboard。
   - 华为、小米各一台：厂商自带输入法。
   - macOS、Windows：系统拼音。
   - Linux：ibus 与 fcitx5。
   - 通过：不丢字、候选框不闪退、焦点不丢、发送后输入框为空且组合态结束，发出的文本包含发送前的预编辑内容。
3. **低配机帧率与资源。** profile 模式，场景含主档或低配档占位图（不要换成纯色）、2–3 张立绘交叉淡入和对话框。采集 `FrameTiming` 的 build+raster。低配通过线：淡入期间持续 ≥30fps，P90 ≤33ms，掉帧率 <5%，峰值内存 <400MB，冷启动到首屏 <3s。中端机和桌面通过线：60fps。把机型、系统版本、用的是主档还是低配档图写进结果。
4. **真实录音与播放。** 按住到录音真正开始 <200ms；mock 或测试音的首块到达后 <300ms 出声；句间空隙 <150ms，听感无爆音。权限拒绝、来电打断和蓝牙耳机要单测。
