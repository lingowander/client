# 自动生成的占位图

这些图全部由仓库内脚本生成，没有使用任何第三方图片或字体。地点、角色和表情写在文件名里；spike 用 Flutter 默认字体把标签叠在画面上。

许可待定（D-17）。生成脚本 `tool/gen_placeholders.py` 随仓库以 GPL-3.0-only 授权，与图片许可不是一回事。

在仓库根目录执行：

```bash
python3 tool/gen_placeholders.py
```

随机种子是 **20261118**。噪声是逐像素整数递推。绘图只用椭圆、多边形和模糊。

背景是不透明的渐变加噪点，WebP 有损质量 85：`bg_{cafe,street,home}_1920x1080.webp` 与 `bg_{cafe,street,home}_1280x720.webp`。

立绘是 RGBA PNG。主档 720×1040、羽化 16px，例如 `mika_smile.png`。低配档 480×694、羽化约 11px，在 `low/` 下，文件名相同。角色 `mika` 和 `protagonist`，表情 `neutral`、`smile`、`happy`、`surprised`、`sad`、`troubled`。

尺寸和 sha256 见 [manifest.json](manifest.json)。
