<!-- SPDX-License-Identifier: GPL-3.0-only -->

# save_sync

本地存档。当前只保存 mock 咖馆开局这一场的进度，不做云同步。

Local save for the mock cafe opening. No cloud sync.

## 位置

文件名：`saves/cafe_opening_v1.json`，放在 `path_provider` 的应用支持目录下。

| 平台 | 典型目录 |
| --- | --- |
| Android | `/data/user/0/com.lingowander.lingowander/files/saves/` |
| iOS | `<App Container>/Library/Application Support/saves/` |
| Linux | `$XDG_DATA_HOME/com.lingowander.lingowander/saves/`，未设置时为 `~/.local/share/com.lingowander.lingowander/saves/` |
| macOS | `~/Library/Application Support/com.lingowander.lingowander/saves/`（沙盒内为容器对应路径） |
| Windows | `%APPDATA%\\com.lingowander\\lingowander\\saves\\` |

测试注入目录或内存存储，不读写真实用户目录。

## 格式

JSON 对象，版本字段为 `version`（当前为 `1`）。无法解析、版本不认识、或字段对不上时，当作没有存档，从开局开始。

```json
{
  "version": 1,
  "scene_id": "s_0042",
  "seed": 1,
  "beat_index": 1,
  "resolved": false,
  "player_inputs": ["An iced latte, please."],
  "beats": [
    {
      "player_input": "",
      "resolved": false,
      "lines": [{"expression": "smile", "text": "Morning. The window seat is free, if you want it."}]
    }
  ]
}
```

`beat_index` 是已经推进到的拍（从 0 起）。`beats` 保存已经显示的对白和对应的玩家输入。

依赖 `path_provider` 的许可证是 BSD-3-Clause，与本仓库的 GPL-3.0-only 兼容。
