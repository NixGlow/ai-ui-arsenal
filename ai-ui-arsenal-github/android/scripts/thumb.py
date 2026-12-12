#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
thumb.py —— 把截图做成「眯眼看」的验收图：200px 缩略图 + 灰度 + 九宫格。

为什么需要它：
    模型看 1080px 原图会被细节骗（圆角、分割线、阴影都在抢注意力）。
    缩到 200px 后细节消失，只剩「哪块重、重心在哪」——和人眯起眼睛
    看到的是同一个信息量。层级对不对，只在这个尺度上判得出来。
    measure.py 内部也在 200px 上算焦点，但它算完就扔了；
    这个脚本把那张图留下来，给模型看。

用法：
    python3 thumb.py build/ui-shots                     # → build/ui-thumbs
    python3 thumb.py build/ui-shots --width 160 --grid
    python3 thumb.py build/ui-shots --out /tmp/t --gray-only

产出（每张原图 2~3 个文件）：
    <name>.thumb.png    200px 宽缩略
    <name>.gray.png     灰度（查「去掉颜色还剩几层」）
    <name>.grid.png     九宫格（查重心落在哪一格，--grid 时才有）

看图方法：android-ui-visual §2.2 的三问。不要用数字替代这一步。
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

try:
    from PIL import Image, ImageDraw
except ImportError:
    print("需要 Pillow：pip install pillow", file=sys.stderr)
    sys.exit(2)

SUFFIXES = (".png", ".jpg", ".jpeg", ".webp")
MARKERS = (".thumb.", ".gray.", ".grid.")


def make_thumb(im: Image.Image, width: int) -> Image.Image:
    ratio = width / im.width
    return im.resize((width, max(1, int(im.height * ratio))), Image.LANCZOS)


def make_grid(im: Image.Image) -> Image.Image:
    out = im.copy()
    d = ImageDraw.Draw(out)
    w, h = out.size
    for i in (1, 2):
        d.line([(w * i / 3, 0), (w * i / 3, h)], fill=(255, 60, 60), width=1)
        d.line([(0, h * i / 3), (w, h * i / 3)], fill=(255, 60, 60), width=1)
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description="生成缩略图 / 灰度 / 九宫格，用于层级验收")
    ap.add_argument("src", help="截图文件或目录")
    ap.add_argument("--out", default="build/ui-thumbs")
    ap.add_argument("--width", type=int, default=200)
    ap.add_argument("--grid", action="store_true", help="额外产出九宫格版本")
    ap.add_argument("--gray-only", action="store_true", help="只产灰度")
    args = ap.parse_args()

    src = Path(args.src)
    if not src.exists():
        print(f"路径不存在：{src}", file=sys.stderr)
        return 2

    files = [src] if src.is_file() else sorted(
        p for p in src.iterdir()
        if p.suffix.lower() in SUFFIXES and not any(m in p.name for m in MARKERS)
    )
    if not files:
        print("没有可处理的图片", file=sys.stderr)
        return 2

    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)

    for p in files:
        try:
            im = Image.open(p).convert("RGB")
        except Exception as exc:  # noqa: BLE001
            print(f"跳过 {p.name}：{exc}", file=sys.stderr)
            continue
        thumb = make_thumb(im, args.width)
        if not args.gray_only:
            thumb.save(out_dir / f"{p.stem}.thumb.png")
        thumb.convert("L").save(out_dir / f"{p.stem}.gray.png")
        if args.grid and not args.gray_only:
            make_grid(thumb).save(out_dir / f"{p.stem}.grid.png")
        print(f"{p.name}  {im.width}x{im.height} → {thumb.width}x{thumb.height}")

    print(f"\n输出目录：{out_dir}")
    print("下一步：逐张 Read *.thumb.png，回答 android-ui-visual §2.2 的三问。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
