#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Part of the Lingowander client. See the repository root LICENSE.
"""Generate the placeholder images in assets/placeholder/.

No third-party pictures and no fonts. Names stay in the filenames.
Texture is coarse blocks so the files stay small. From the repository root,
with the pins in tool/requirements.txt:

    python3 tool/gen_placeholders.py
    python3 tool/verify_placeholders.py

Random seed: 20261118
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SEED = 20261118
GENERATED_ON = "2026-12-01"
WEBP_QUALITY = 85
WEBP_METHOD = 6
PNG_COMPRESS_LEVEL = 9
LICENSE_TEXT = "待定，等 D-17"
SOURCE_TEXT = "由 tool/gen_placeholders.py 程序生成，无 AI、无第三方素材"
EXPRESSIONS = ("neutral", "smile", "happy", "surprised", "sad", "troubled")
CHARACTERS = ("mika", "protagonist")
PLACES = ("cafe", "street", "home")
TINTS = {
    "neutral": (0, 0, 0),
    "smile": (22, 8, -8),
    "happy": (34, 18, -12),
    "surprised": (-8, 14, 28),
    "sad": (-14, -6, 24),
    "troubled": (16, -12, 20),
}


def _forbid_fonts() -> None:
    source = Path(__file__).read_text(encoding="utf-8")
    if ("Image" + "Font") in source or ("." + "text(") in source:
        raise SystemExit("generator must not reference fonts or text drawing")


def mix_seed(base: int, *parts: object) -> int:
    value = base & 0xFFFFFFFF
    for part in parts:
        for byte in str(part).encode("utf-8"):
            value ^= byte
            value = (value * 0x01000193) & 0xFFFFFFFF
    return value


def lcg_noise(height: int, width: int, seed: int, amplitude: int) -> np.ndarray:
    index = np.arange(height * width, dtype=np.uint64).reshape(height, width)
    span = amplitude * 2 + 1
    planes = []
    for salt in (0x9E3779B1, 0x85EBCA6B, 0xC2B2AE35):
        mixed = (index + np.uint64(seed + salt)) & np.uint64(0xFFFFFFFF)
        mixed ^= mixed >> np.uint64(16)
        mixed = (mixed * np.uint64(0x7FEB352D)) & np.uint64(0xFFFFFFFF)
        mixed ^= mixed >> np.uint64(15)
        mixed = (mixed * np.uint64(0x846CA68B)) & np.uint64(0xFFFFFFFF)
        mixed ^= mixed >> np.uint64(16)
        planes.append((mixed % np.uint64(span)).astype(np.int16) - np.int16(amplitude))
    return np.stack(planes, axis=-1)


def block_noise(height: int, width: int, seed: int, amplitude: int, cell: int) -> np.ndarray:
    """Coarse blocks, not per-pixel grain. Flat regions stay compressible."""
    cells_y = max(1, math.ceil(height / cell))
    cells_x = max(1, math.ceil(width / cell))
    small = lcg_noise(cells_y, cells_x, seed, amplitude)
    tiled = np.repeat(np.repeat(small, cell, axis=0), cell, axis=1)
    return tiled[:height, :width]


def _gradient(height: int, width: int, top: tuple[int, int, int], bottom: tuple[int, int, int], drift: tuple[int, int, int]) -> np.ndarray:
    y = np.linspace(0.0, 1.0, height, dtype=np.float32)[:, None, None]
    x = np.linspace(0.0, 1.0, width, dtype=np.float32)[None, :, None]
    color = np.array(top, np.float32) * (1.0 - y) + np.array(bottom, np.float32) * y
    return color + (x - 0.5) * np.array(drift, np.float32)


def _draw_place(draw: ImageDraw.ImageDraw, width: int, height: int, place: str) -> None:
    def px(xn: float, yn: float) -> tuple[float, float]:
        return (xn * width, yn * height)

    def ellipse(xn: float, yn: float, rx: float, ry: float, fill: tuple[int, int, int]) -> None:
        cx, cy = px(xn, yn)
        rw, rh = rx * width, ry * height
        draw.ellipse((cx - rw, cy - rh, cx + rw, cy + rh), fill=fill)

    def rect(x0: float, y0: float, x1: float, y1: float, fill: tuple[int, int, int]) -> None:
        draw.rectangle((*px(x0, y0), *px(x1, y1)), fill=fill)

    if place == "cafe":
        rect(0.06, 0.10, 0.28, 0.42, (168, 196, 206))
        rect(0.08, 0.12, 0.26, 0.40, (92, 140, 156))
        ellipse(0.72, 0.22, 0.10, 0.12, (255, 214, 120))
        ellipse(0.72, 0.22, 0.04, 0.05, (255, 244, 210))
        rect(0.0, 0.72, 1.0, 1.0, (92, 58, 40))
        rect(0.18, 0.62, 0.86, 0.74, (124, 78, 52))
    elif place == "street":
        rect(0.0, 0.28, 0.22, 0.78, (22, 28, 44))
        rect(0.24, 0.18, 0.46, 0.78, (32, 40, 62))
        rect(0.50, 0.34, 0.74, 0.78, (18, 24, 38))
        rect(0.78, 0.22, 1.0, 0.78, (40, 48, 70))
        ellipse(0.80, 0.16, 0.06, 0.08, (236, 232, 210))
        rect(0.0, 0.78, 1.0, 1.0, (54, 56, 60))
    else:
        rect(0.12, 0.14, 0.40, 0.46, (186, 206, 196))
        rect(0.22, 0.14, 0.30, 0.46, (150, 170, 160))
        rect(0.12, 0.28, 0.40, 0.32, (150, 170, 160))
        rect(0.58, 0.62, 0.96, 0.86, (96, 122, 104))
        ellipse(0.78, 0.24, 0.07, 0.09, (255, 220, 150))
        rect(0.0, 0.86, 1.0, 1.0, (150, 132, 108))


def render_background(width: int, height: int, place: str, seed: int) -> Image.Image:
    palettes = {
        "cafe": ((86, 48, 36), (206, 156, 108), (36, 18, 8)),
        "street": ((18, 28, 62), (118, 128, 142), (24, 16, 8)),
        "home": ((78, 108, 96), (214, 206, 186), (18, 28, 16)),
    }
    top, bottom, drift = palettes[place]
    image = Image.fromarray(np.clip(_gradient(height, width, top, bottom, drift), 0, 255).astype(np.uint8), "RGB")
    _draw_place(ImageDraw.Draw(image), width, height, place)
    noisy = np.asarray(image).astype(np.int16)
    noisy += block_noise(height, width, mix_seed(seed, "bg", place, width, height), 18, 48)
    return Image.fromarray(np.clip(noisy, 0, 255).astype(np.uint8), "RGB")


def _arc(cx: float, cy: float, rx: float, ry: float, a0: float, a1: float, width: float) -> list[tuple[float, float]]:
    outer = []
    inner = []
    steps = 28
    for i in range(steps + 1):
        angle = a0 + (a1 - a0) * i / steps
        outer.append((cx + math.cos(angle) * rx, cy + math.sin(angle) * ry))
        inner.append((cx + math.cos(angle) * (rx - width), cy + math.sin(angle) * (ry - width * 0.65)))
    return outer + inner[::-1]


def render_sprite(width: int, height: int, character: str, expression: str, feather: int, seed: int) -> Image.Image:
    rgb = Image.new("RGB", (width, height), (0, 0, 0))
    mask = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(rgb)
    mask_draw = ImageDraw.Draw(mask)

    def p(xn: float, yn: float) -> tuple[float, float]:
        return (xn * width, yn * height)

    def poly(points: list[tuple[float, float]], fill: tuple[int, int, int], silhouette: bool = False) -> None:
        pix = [p(x, y) for x, y in points]
        draw.polygon(pix, fill=fill)
        if silhouette:
            mask_draw.polygon(pix, fill=255)

    def oval(xn: float, yn: float, rx: float, ry: float, fill: tuple[int, int, int], silhouette: bool = False) -> None:
        cx, cy = p(xn, yn)
        box = (cx - rx * width, cy - ry * height, cx + rx * width, cy + ry * height)
        draw.ellipse(box, fill=fill)
        if silhouette:
            mask_draw.ellipse(box, fill=255)

    if character == "mika":
        hair, skin, cloth = (122, 64, 58), (236, 204, 184), (42, 118, 128)
        poly([(0.22, 0.44), (0.78, 0.44), (0.90, 0.99), (0.10, 0.99)], cloth, True)
        oval(0.50, 0.26, 0.24, 0.16, hair, True)
        oval(0.50, 0.32, 0.18, 0.145, skin, True)
        poly([(0.30, 0.18), (0.70, 0.18), (0.64, 0.30), (0.36, 0.30)], hair)
    else:
        hair, skin, cloth = (36, 42, 64), (214, 186, 166), (58, 68, 138)
        poly([(0.30, 0.42), (0.70, 0.42), (0.80, 0.99), (0.20, 0.99)], cloth, True)
        oval(0.50, 0.30, 0.16, 0.13, skin, True)
        for dx, dy in ((-0.16, 0.16), (-0.08, 0.08), (0.0, 0.05), (0.08, 0.08), (0.16, 0.16)):
            poly([(0.50 + dx, 0.16 + dy), (0.50 + dx - 0.05, 0.30), (0.50 + dx + 0.05, 0.30)], hair, True)

    tinted = np.clip(np.asarray(rgb).astype(np.int16) + np.array(TINTS[expression], np.int16), 0, 255).astype(np.uint8)
    rgb = Image.fromarray(tinted, "RGB")
    draw = ImageDraw.Draw(rgb)
    ink = (28, 24, 32)

    def mouth(sign: float, scale: float) -> None:
        cx, cy = p(0.50, 0.355)
        a0, a1 = (0.15, math.pi - 0.15) if sign > 0 else (math.pi + 0.2, math.tau - 0.2)
        draw.polygon(_arc(cx, cy, 0.07 * scale * width, 0.028 * scale * height, a0, a1, max(3.0, width * 0.012)), fill=ink)

    def eye(xn: float, scale: float) -> None:
        oval(xn, 0.30, 0.035 * scale, 0.018 * scale, ink)

    def brow(xn: float, yn: float, tilt: float) -> None:
        poly([(xn - 0.05, yn), (xn + 0.05, yn + tilt), (xn + 0.05, yn + tilt + 0.012), (xn - 0.05, yn + 0.012)], ink)

    if expression == "surprised":
        eye(0.43, 1.45)
        eye(0.57, 1.45)
        brow(0.43, 0.245, -0.01)
        brow(0.57, 0.245, 0.01)
        oval(0.50, 0.365, 0.035, 0.028, ink)
    elif expression == "happy":
        cx, cy = p(0.43, 0.305)
        draw.polygon(_arc(cx, cy, 0.04 * width, 0.02 * height, math.pi + 0.2, math.tau - 0.2, width * 0.01), fill=ink)
        cx, cy = p(0.57, 0.305)
        draw.polygon(_arc(cx, cy, 0.04 * width, 0.02 * height, math.pi + 0.2, math.tau - 0.2, width * 0.01), fill=ink)
        oval(0.36, 0.34, 0.03, 0.016, (214, 112, 112))
        oval(0.64, 0.34, 0.03, 0.016, (214, 112, 112))
        mouth(1, 1.35)
    elif expression == "smile":
        eye(0.43, 1.0)
        eye(0.57, 1.0)
        brow(0.43, 0.255, 0.0)
        brow(0.57, 0.255, 0.0)
        mouth(1, 1.0)
    elif expression == "sad":
        eye(0.43, 0.9)
        eye(0.57, 0.9)
        brow(0.43, 0.26, 0.02)
        brow(0.57, 0.26, -0.02)
        mouth(-1, 1.0)
    elif expression == "troubled":
        eye(0.43, 1.0)
        eye(0.57, 1.0)
        brow(0.43, 0.25, -0.02)
        brow(0.57, 0.25, 0.02)
        poly([(0.44, 0.36), (0.50, 0.345), (0.56, 0.36), (0.56, 0.372), (0.50, 0.358), (0.44, 0.372)], ink)
    else:
        eye(0.43, 1.0)
        eye(0.57, 1.0)
        brow(0.43, 0.255, 0.0)
        brow(0.57, 0.255, 0.0)
        poly([(0.45, 0.355), (0.55, 0.355), (0.55, 0.370), (0.45, 0.370)], ink)

    emblem = (248, 236, 214)
    shapes = {
        "neutral": lambda: poly([(0.50, 0.58), (0.56, 0.64), (0.50, 0.70), (0.44, 0.64)], emblem),
        "smile": lambda: poly([(0.50, 0.58), (0.58, 0.70), (0.42, 0.70)], emblem),
        "happy": lambda: (oval(0.45, 0.64, 0.035, 0.028, emblem), oval(0.55, 0.64, 0.035, 0.028, emblem)),
        "surprised": lambda: (oval(0.50, 0.64, 0.055, 0.045, emblem), oval(0.50, 0.64, 0.028, 0.022, ink)),
        "sad": lambda: poly([(0.42, 0.58), (0.58, 0.58), (0.50, 0.70)], emblem),
        "troubled": lambda: (
            poly([(0.42, 0.58), (0.46, 0.58), (0.58, 0.70), (0.54, 0.70)], emblem),
            poly([(0.54, 0.58), (0.58, 0.58), (0.46, 0.70), (0.42, 0.70)], emblem),
        ),
    }
    shapes[expression]()

    hard = np.asarray(mask)
    grain = block_noise(height, width, mix_seed(seed, "sp", character, expression, width, height), 10, 32)
    color = np.clip(np.asarray(rgb).astype(np.int16) + grain, 0, 255).astype(np.uint8)
    soft = np.asarray(mask.filter(ImageFilter.BoxBlur(feather)), dtype=np.int16)
    # Fewer alpha steps keep the feather, and give PNG long runs to compress.
    stepped = (np.clip(np.rint(soft / 16.0) * 16, 0, 255)).astype(np.uint8)
    stepped[soft <= 0] = 0
    stepped[soft >= 248] = 255
    blurred = np.asarray(Image.fromarray(np.asarray(rgb), "RGB").filter(ImageFilter.BoxBlur(max(1, feather // 4))))
    out = np.zeros((height, width, 4), np.uint8)
    out[..., :3] = np.where((hard > 0)[..., None], color, blurred)
    out[..., 3] = stepped
    out[out[..., 3] == 0, :3] = 0
    return Image.fromarray(out, "RGBA")


def _check(path: Path, info: dict[str, object]) -> None:
    if float(info["std"]) < 12:
        raise SystemExit(f"{path} is too flat")
    size = int(info["bytes"])
    if size < 2_048:
        raise SystemExit(f"{path} compressed to {size} bytes")
    if path.suffix == ".png":
        if info.get("alphaMin") != 0 or info.get("alphaMax") != 255 or int(info.get("featherPixels", 0)) < 1000:
            raise SystemExit(f"{path} feather or alpha is wrong")


def _write_provenance(out: Path, files: list[dict[str, object]], seed: int) -> None:
    lines = [
        "# 占位素材来源登记",
        "",
        "本表覆盖本目录里的每一个图像文件。唯一来源是 `tool/gen_placeholders.py`。生成时不访问网络，不读取外部图片、字体或图标，画面中不绘制文字。",
        "",
        "生成日期是脚本里的固定参数。许可在决定之前保持下面这一句，不另选协议。",
        "",
        "| 文件路径 | 来源 | 种子或参数 | 生成日期 | sha256 | 许可 |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for info in files:
        width = info["width"]
        height = info["height"]
        kind = "webp_quality=85; webp_method=6; lossless=false" if str(info["file"]).endswith(".webp") else "png_compress_level=9; optimize=true"
        params = (
            f"seed={seed}; size={width}x{height}; {kind}; "
            f"pillow={Image.__version__}; numpy={np.__version__}"
        )
        lines.append(
            f"| {info['file']} | {SOURCE_TEXT} | {params} | {GENERATED_ON} | {info['sha256']} | {LICENSE_TEXT} |"
        )
    (out / "PROVENANCE.md").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def generate(out: Path, seed: int) -> None:
    _forbid_fonts()
    out.mkdir(parents=True, exist_ok=True)
    (out / "low").mkdir(exist_ok=True)
    written: list[Path] = []
    for place in PLACES:
        for label, width, height in (("1920x1080", 1920, 1080), ("1280x720", 1280, 720)):
            path = out / f"bg_{place}_{label}.webp"
            render_background(width, height, place, seed).save(
                path, format="WEBP", quality=WEBP_QUALITY, method=WEBP_METHOD, lossless=False
            )
            written.append(path)
    for character in CHARACTERS:
        for expression in EXPRESSIONS:
            for folder, width, height, feather in (("", 720, 1040, 16), ("low", 480, 694, 11)):
                path = (out / folder if folder else out) / f"{character}_{expression}.png"
                render_sprite(width, height, character, expression, feather, seed).save(
                    path, format="PNG", optimize=True, compress_level=PNG_COMPRESS_LEVEL
                )
                written.append(path)

    files = []
    for path in written:
        image = Image.open(path)
        image.load()
        arr = np.asarray(image)
        info: dict[str, object] = {
            "file": f"assets/placeholder/{path.relative_to(out).as_posix()}",
            "bytes": path.stat().st_size,
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
            "width": image.width,
            "height": image.height,
            "mode": image.mode,
            "std": round(float(arr[..., :3].std()), 2),
        }
        if arr.shape[-1] == 4:
            alpha = arr[..., 3]
            info["alphaMin"] = int(alpha.min())
            info["alphaMax"] = int(alpha.max())
            info["featherPixels"] = int(((alpha > 0) & (alpha < 255)).sum())
        _check(path, info)
        files.append(info)
    import PIL

    manifest = {
        "generator": "tool/gen_placeholders.py",
        "command": "python3 tool/gen_placeholders.py",
        "seed": seed,
        "webpQuality": WEBP_QUALITY,
        "fontsUsed": False,
        "thirdPartyImagesUsed": False,
        "license": LICENSE_TEXT,
        "scriptLicense": "GPL-3.0-only",
        "pillow": PIL.__version__,
        "numpy": np.__version__,
        "generatedOn": GENERATED_ON,
        "source": SOURCE_TEXT,
        "files": files,
    }
    (out / "manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    _write_provenance(out, files, seed)
    total = sum(int(item["bytes"]) for item in files)
    print(f"wrote {len(written)} images, seed {seed}, {total} bytes")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=None)
    parser.add_argument("--seed", type=int, default=SEED)
    args = parser.parse_args()
    generate(args.out or Path(__file__).resolve().parents[1] / "assets" / "placeholder", args.seed)


if __name__ == "__main__":
    main()
