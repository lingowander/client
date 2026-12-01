#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
# Part of the Lingowander client. See the repository root LICENSE.
"""Regenerate assets/placeholder and check format, alpha, and provenance."""

from __future__ import annotations

import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
COMMITTED = ROOT / "assets" / "placeholder"
GENERATOR = ROOT / "tool" / "gen_placeholders.py"
LICENSE_TEXT = "待定，等 D-17"
SOURCE_TEXT = "由 tool/gen_placeholders.py 程序生成，无 AI、无第三方素材"
REQUIRED_NUMPY = "1.26.4"
REQUIRED_PILLOW = "10.2.0"

BACKGROUNDS = {
    "bg_cafe_1920x1080.webp": (1920, 1080),
    "bg_street_1920x1080.webp": (1920, 1080),
    "bg_home_1920x1080.webp": (1920, 1080),
    "bg_cafe_1280x720.webp": (1280, 720),
    "bg_street_1280x720.webp": (1280, 720),
    "bg_home_1280x720.webp": (1280, 720),
}
EXPRESSIONS = ("neutral", "smile", "happy", "surprised", "sad", "troubled")
CHARACTERS = ("mika", "protagonist")
PORTRAIT_MAIN = (720, 1040)
PORTRAIT_LOW = (480, 694)


def fail(message: str) -> None:
    raise SystemExit(message)


def expected_images() -> dict[str, tuple[int, int]]:
    found = dict(BACKGROUNDS)
    for character in CHARACTERS:
        for expression in EXPRESSIONS:
            stem = f"{character}_{expression}.png"
            found[stem] = PORTRAIT_MAIN
            found[f"low/{stem}"] = PORTRAIT_LOW
    return found


def check_image(path: Path, size: tuple[int, int]) -> None:
    image = Image.open(path)
    image.load()
    if image.size != size:
        fail(f"{path.name} size {image.size}, expected {size}")
    array = np.asarray(image)
    if path.suffix == ".webp":
        header = path.read_bytes()[12:16]
        if image.format != "WEBP" or image.mode != "RGB" or header != b"VP8 ":
            fail(f"{path.name} is not an opaque lossy WebP")
    else:
        if image.format != "PNG" or image.mode != "RGBA":
            fail(f"{path.name} is not an RGBA PNG")
        alpha = array[..., 3]
        partial = int(((alpha > 0) & (alpha < 255)).sum())
        if int(alpha.min()) != 0 or int(alpha.max()) != 255 or partial < 1000:
            fail(f"{path.name} is missing a feathered alpha channel")
    if float(array[..., :3].std()) < 12:
        fail(f"{path.name} is too flat for a frame-rate stand-in")


def parse_provenance(text: str) -> dict[str, dict[str, str]]:
    rows = {}
    for line in text.splitlines():
        if not line.startswith("| assets/"):
            continue
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if len(cells) != 6:
            fail(f"provenance row has {len(cells)} columns: {line}")
        path, source, _params, _date, digest, license_text = cells
        if source != SOURCE_TEXT or license_text != LICENSE_TEXT:
            fail(f"provenance license or source is wrong for {path}")
        rows[path] = {"sha256": digest}
    return rows


def check_tree(tree: Path) -> int:
    if np.__version__ != REQUIRED_NUMPY or Image.__version__ != REQUIRED_PILLOW:
        fail(f"need numpy {REQUIRED_NUMPY} and pillow {REQUIRED_PILLOW}")
    expected = expected_images()
    total = 0
    for rel, size in expected.items():
        path = tree / rel
        if not path.is_file():
            fail(f"missing {rel}")
        check_image(path, size)
        total += path.stat().st_size
    provenance = parse_provenance((tree / "PROVENANCE.md").read_text(encoding="utf-8"))
    image_paths = {f"assets/placeholder/{rel}" for rel in expected}
    if set(provenance) != image_paths:
        fail("PROVENANCE.md does not cover exactly the image files")
    import hashlib

    for rel in expected:
        digest = hashlib.sha256((tree / rel).read_bytes()).hexdigest()
        recorded = provenance[f"assets/placeholder/{rel}"]["sha256"]
        if digest != recorded:
            fail(f"sha256 mismatch for {rel}")
    return total


def compare_bytes(committed: Path, generated: Path) -> None:
    expected = set(expected_images())
    expected.update({"PROVENANCE.md", "manifest.json"})
    for rel in sorted(expected):
        left = committed / rel
        right = generated / rel
        if not left.is_file() or left.read_bytes() != right.read_bytes():
            fail(f"committed file does not match regeneration: {rel}")


def check_dep5() -> None:
    text = (ROOT / ".reuse" / "dep5").read_text(encoding="utf-8")
    if LICENSE_TEXT not in text:
        fail("dep5 does not record the pending image license")
    if "CC0" in text or "GPL-3.0" in text or "MIT" in text:
        fail("dep5 must not pick a concrete image license")


def main() -> None:
    check_dep5()
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.check_call(
            [sys.executable, str(GENERATOR), "--out", tmp, "--seed", "20261118"],
            cwd=ROOT,
        )
        generated = Path(tmp)
        total = check_tree(generated)
        check_tree(COMMITTED)
        compare_bytes(COMMITTED, generated)
    print(f"placeholder images ok, {total} bytes")


if __name__ == "__main__":
    main()
