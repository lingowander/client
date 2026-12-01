# 自动生成的占位图

这些图全部由仓库内脚本生成，没有使用任何第三方图片、字体或图标，画面里不画文字。地点、角色和表情写在文件名里。spike 用 Flutter 默认字体把标签叠在画面上。

图片许可是「待定，等 D-17」。`.reuse/dep5` 和 [PROVENANCE.md](PROVENANCE.md) 用的是同一句，没有另选协议。生成脚本 `tool/gen_placeholders.py` 随仓库以 GPL-3.0-only 授权，与图片许可不是一回事。

这些是几何占位，不能用于 W2-03 的一致性实验。

在仓库根目录执行。依赖版本固定在 `tool/requirements.txt`（numpy 1.26.4、Pillow 10.2.0）：

```bash
python3 -m pip install -r tool/requirements.txt
python3 tool/gen_placeholders.py
python3 tool/verify_placeholders.py
```

随机种子是 **20261118**。纹理是固定种子的色块，不是逐像素噪点，这样 PNG 和 WebP 才能压小。`verify_placeholders.py` 会重新生成，并核对尺寸和格式、立绘的 alpha 通道，以及登记表覆盖每个文件且 sha256 一致。

背景是不透明的渐变、几何轮廓和色块，有损 WebP，质量 85：`bg_{cafe,street,home}_1920x1080.webp` 与 `bg_{cafe,street,home}_1280x720.webp`。三个场景色调不同。

立绘是 RGBA PNG。主档 720×1040、边缘羽化约 16px，例如 `mika_smile.png`。低配档 480×694、羽化约 11px，放在 `low/`，文件名相同。角色 `mika` 和 `protagonist`，表情与 lingo_protocol 的 `expression` 枚举一致：`neutral`、`smile`、`happy`、`surprised`、`sad`、`troubled`。

尺寸、sha256 和总体积见 [manifest.json](manifest.json)。生成脚本结束时会打印图像字节数。
