# prompts

提示词放在这里，由 `manifest.json` 登记。每个模板文件开头写 `prompt_id`、`prompt_version` 和 `task_type`，并与清单一致。`prompt_id` 和 `prompt_version` 是两个字段。

当前登记：

| prompt_id | prompt_version | 文件 |
| --- | --- | --- |
| `turn` | `0.1.0` | `turn/cafe_opening_v0.1.0.md` |
| `turn_analysis` | `0.1.0` | `turn_analysis/cafe_opening_v0.1.0.md` |

`turn` 的编号会写进 `turn_output.meta`。`turn_analysis` 的 v0 载荷没有 meta，编号记在会话日志里。
