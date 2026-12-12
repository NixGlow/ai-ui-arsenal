#!/usr/bin/env python3
"""style_check.py —— 证明「改造真的发生了」。

为什么需要这个脚本：
    AI 最省力的作弊是「改主题色 + 加一个悬浮导航栏」，然后把旧截图当新截图交。
    代码层面的检查（lint-ui）看不出来，因为它查的是「有没有用对 API」，
    不是「这一屏到底变没变」。唯一可靠的判据是：改造前后的截图逐像素比。

用法：
    python3 style_check.py --before build/ui-baseline --after build/ui-shots
    python3 style_check.py --before a --after b --style m3e --src app/src/main/java
    python3 style_check.py --before a --after b --md build/restyle-report.md

退出码：
    0  每一屏都有肉眼可见的改动
    1  有页面只改了一小块（可能是导航栏 / 状态栏，不是整屏改造）
    3  有页面等于没改 —— 这次改造不成立
    2  用法错误 / 截图不足
"""

from __future__ import annotations

import argparse
import os
import sys
import unicodedata
from pathlib import Path

IMG_EXT = {".png", ".jpg", ".jpeg", ".webp", ".bmp"}

# 判定阈值（像素差 > 12 才算「变了」，容忍抗锯齿与 JPEG/PNG 重编码噪声）
DELTA = 12
IDENTICAL = 0.0
NEGLIGIBLE = 0.01     # < 1% 像素变化 → 肉眼不可辨
LOCAL_MIN = 0.05      # < 5% 且变化区域集中 → 只改了局部
ROW_SPAN_MIN = 0.30   # 变化只覆盖不到 30% 的纵向范围 → 局部

# ---------------------------------------------------------------- 风格签名
# 只做「类别覆盖」统计，不做 API 正确性判断——那是 lint-ui 的活。
SIGNATURE_SETS = {
    "m3e": {
        "主题": r"MotionScheme|motionScheme",
        "形状": r"MaterialShapes|RoundedPolygon|Morph\s*\(|\.toShape\s*\(",
        "组件": r"ButtonGroup|SplitButton|LoadingIndicator|FloatingActionButtonMenu"
                r"|FlexibleBottomAppBar|ToggleButton|expandedHeight\s*=",
        "字阶": r"Emphasized|fontVariationSettings",
        "圆角": r"RoundedCornerShape\s*\(\s*(?:2[0-9]|3[0-9])\s*\.dp"
                r"|extraLarge|CornerSize\s*\(\s*(?:2[0-9]|3[0-9])",
    },
    # Linear 层的五类签名：画布 / 强调 / 描边 / 字阶 / 圆角。
    # 它没有「组件」这一类，因为 Linear 不用专属组件，用的是布局纪律。
    # 五类里前三类是硬指标：没有近黑画布、没有靛蓝、没有发丝描边，
    # 就还是 MD3 换了个深色主题。
    "linear": {
        "画布": r"0x[Ff]{2}(?:08090A|0F1011|191A1B|1F2023)\b"
                r"|MarketingBlack|LinearCanvas|surfaceLadder",
        "强调": r"0x[Ff]{2}(?:5E6AD2|828FFF|A8B1FF)\b|LinearIndigo",
        "描边": r"BorderStroke\s*\(\s*1(?:\.0)?\s*\.dp"
                r"|Color\.White\.copy\s*\(\s*alpha\s*=\s*0?\.0[0-9]",
        "字阶": r"FontWeight\s*\(\s*5[12]0\s*\)"
                r"|fontWeight\s*=\s*FontWeight\s*\(\s*5[12]0\s*\)"
                r"|letterSpacing\s*=\s*\(\s*-\s*0?\.0[0-9]",
        "圆角": r"RoundedCornerShape\s*\(\s*(?:4|6|8|12)(?:\.0)?\s*\.dp",
    },
}

# 反签名：出现即证伪。不是「少了什么」，而是「多了不该有的东西」。
# 这一层比签名覆盖更硬——M3E 项目搬过来只改颜色时，
# 签名可能凑够 3 类（圆角/描边很好糊），但投影和渐变会立刻露馅。
ANTI_SIGNATURES = {
    "linear": {
        "投影": r"(?:shadowElevation|tonalElevation)\s*=\s*[1-9]|Modifier\.shadow\s*\(",
        "渐变": r"Brush\.(?:linear|radial|sweep|vertical|horizontal)Gradient",
        "大圆角": r"RoundedCornerShape\s*\(\s*(?:1[6-9]|[2-9][0-9])\s*\.dp",
    },
}

STYLE_LABEL = {"m3e": "M3E", "md3": "MD3", "miuix": "Miuix", "linear": "Linear"}

SIGNATURES = SIGNATURE_SETS["m3e"]


def sigs_for(style: str) -> dict[str, str]:
    return SIGNATURE_SETS.get(style, SIGNATURES)

C_IDENT, C_NEG, C_LOCAL, C_OK, C_MISS = "IDENTICAL", "NEGLIGIBLE", "LOCAL", "OK", "MISSING"


# ---------------------------------------------------------------- 文本宽度
def dwidth(s: str) -> int:
    return sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)


def pad(s: str, n: int) -> str:
    return s + " " * max(0, n - dwidth(s))


# ---------------------------------------------------------------- 图片
def load_rgb(path: Path, size: tuple[int, int] | None = None):
    from PIL import Image
    im = Image.open(path)
    if im.mode in ("RGBA", "LA", "P"):
        im = im.convert("RGBA")
        bg = Image.new("RGBA", im.size, (255, 255, 255, 255))
        im = Image.alpha_composite(bg, im)
    im = im.convert("RGB")
    resized = False
    if size and im.size != size:
        im = im.resize(size, Image.LANCZOS)
        resized = True
    return im, resized


def compare(before: Path, after: Path):
    """返回 (ratio, verdict, row_span, resized, max_delta)。"""
    import numpy as np
    a_img, _ = load_rgb(before)
    b_img, resized = load_rgb(after, a_img.size)
    a = np.asarray(a_img, dtype=np.int16)
    b = np.asarray(b_img, dtype=np.int16)
    delta = np.abs(a - b).max(axis=2)
    mask = delta > DELTA
    ratio = float(mask.mean())
    max_delta = int(delta.max())

    if max_delta == 0:
        return 0.0, C_IDENT, 0.0, resized, 0
    if ratio < NEGLIGIBLE:
        return ratio, C_NEG, 0.0, resized, max_delta

    rows = np.where(mask.any(axis=1))[0]
    row_span = float((rows.max() - rows.min() + 1) / mask.shape[0]) if len(rows) else 0.0
    if ratio < LOCAL_MIN or row_span < ROW_SPAN_MIN:
        return ratio, C_LOCAL, row_span, resized, max_delta
    return ratio, C_OK, row_span, resized, max_delta


def collect(d: Path) -> dict[str, Path]:
    out: dict[str, Path] = {}
    if not d.is_dir():
        return out
    for p in sorted(d.rglob("*")):
        if p.is_file() and p.suffix.lower() in IMG_EXT:
            key = p.stem
            if key in out:                      # 同名不同格式：用相对路径区分
                key = str(p.relative_to(d))
            out[key] = p
    return out


# ---------------------------------------------------------------- 风格签名
def style_signatures(src: Path, style: str = "m3e"):
    """返回 (各类别命中数, 界面文件数, 含签名的界面文件数, 反签名命中数)。"""
    import re
    sigs = sigs_for(style)
    anti_pats = ANTI_SIGNATURES.get(style, {})
    counts = {k: 0 for k in sigs}
    anti = {k: 0 for k in anti_pats}
    screens = 0
    screens_with_sig = 0
    exts = {".kt", ".java"}
    for p in src.rglob("*"):
        if not p.is_file() or p.suffix not in exts:
            continue
        rel = "/".join(p.parts)
        if any(x in rel for x in ("/build/", "/.skills/", "/.agent/", "/.claude/",
                                  "/designsystem/", "/.git/")):
            continue
        try:
            text = p.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        if "@Composable" in text:
            screens += 1
        hit = False
        for name, pat in sigs.items():
            n = len(re.findall(pat, text))
            if n:
                counts[name] += n
                hit = True
        for name, pat in anti_pats.items():
            anti[name] += len(re.findall(pat, text))
        if hit and "@Composable" in text:
            screens_with_sig += 1
    return counts, screens, screens_with_sig, anti


# ---------------------------------------------------------------- 主流程
def main() -> int:
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--before", required=True)
    ap.add_argument("--after", required=True)
    ap.add_argument("--style", choices=["m3e", "md3", "miuix", "linear"], default="m3e",
                    help="这一轮改造的目标风格层，默认 m3e（本包的默认层）")
    ap.add_argument("--src", default=None, help="源码目录，默认自动探测 app/src/main/java")
    ap.add_argument("--require-style", action="store_true",
                    help="兼容旧用法；m3e 现在默认就要求签名 ≥3 类")
    ap.add_argument("--allow-color-only", action="store_true",
                    help="显式接受「只换配色」：签名不足也放行，但会在证据里留 color_only=true")
    ap.add_argument("--allow-single", action="store_true",
                    help="显式接受只比对 1 屏（单页应用），默认覆盖不足判失败")
    ap.add_argument("--md", default=None, help="把结果写成 Markdown 表格")
    ap.add_argument("--no-color", action="store_true")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    before_dir = Path(args.before)
    after_dir = Path(args.after)
    for d in (before_dir, after_dir):
        if not d.is_dir():
            print(f"目录不存在：{d}", file=sys.stderr)
            return 2

    before = collect(before_dir)
    after = collect(after_dir)
    if not before:
        print(f"{before_dir} 里没有截图 —— 没有基线就没法证明改造发生过", file=sys.stderr)
        return 2

    keys = sorted(before)
    missing = [k for k in keys if k not in after]
    extra = [k for k in sorted(after) if k not in before]
    pairs = [k for k in keys if k in after]

    if not pairs:
        print("没有任何一屏能配上对。改造后必须逐屏重拍，不能只交一张。", file=sys.stderr)
        return 2

    only_one = len(pairs) < 2 and not args.allow_single

    rows = []
    for k in pairs:
        ratio, verdict, span, resized, mx = compare(before[k], after[k])
        rows.append(dict(key=k, ratio=ratio, verdict=verdict, span=span,
                         resized=resized, max_delta=mx,
                         before=str(before[k]), after=str(after[k])))

    n_ident = sum(r["verdict"] == C_IDENT for r in rows)
    n_neg = sum(r["verdict"] == C_NEG for r in rows)
    n_local = sum(r["verdict"] == C_LOCAL for r in rows)
    n_ok = sum(r["verdict"] == C_OK for r in rows)

    # v3.9.4：签名统计从「可选」改成「总是执行」。
    # 旧版只有同时给 --style 和 --src 才统计，于是少传一个参数，
    # evidence 里的 categories 就是空字符串，audit-claims 的
    # 「签名 < 3 类 = 只换了套色」判据整条失效 —— 换套深色主题就能过。
    def guess_src() -> Path | None:
        env = os.environ.get("UI_SRC")
        if env and Path(env).is_dir():
            return Path(env)
        for base in (Path.cwd(), before_dir.resolve().parent, after_dir.resolve().parent):
            for rel in ("app/src/main/java", "src/main/java"):
                cand = base / rel
                if cand.is_dir():
                    return cand
        return None

    src = Path(args.src) if args.src else guess_src()
    style_info = None
    if src and src.is_dir():
        counts, screens, with_sig, anti = style_signatures(src, args.style)
        style_info = dict(counts=counts, screens=screens, with_sig=with_sig,
                          got=sum(1 for v in counts.values() if v > 0),
                          anti=anti, anti_total=sum(anti.values()),
                          src=str(src), no_src=False)
    else:
        style_info = dict(counts={k: 0 for k in sigs_for(args.style)}, screens=0,
                          with_sig=0, got=0, anti={}, anti_total=0, src="", no_src=True)

    # 先算签名结论，JSON 输出也要用
    sig_required = (args.style in ("m3e", "linear")) and not args.allow_color_only
    _got = style_info["got"]
    _no_src = style_info.get("no_src", False)
    _anti = style_info.get("anti", {})
    style_ok = True
    sig_note = ""
    if _no_src:
        style_ok = False
        sig_note = "找不到源码目录，无法统计风格签名——这次改造无法被证明"
    elif any(_anti.values()):
        style_ok = False
        bits = "、".join(f"{k} {v} 处" for k, v in _anti.items() if v)
        sig_note = f"反签名命中（{bits}）—— 这是 MD3 的深度模型，不是 {STYLE_LABEL.get(args.style, args.style)}"
    elif sig_required and _got < 3:
        style_ok = False
        sig_note = f"风格签名只有 {_got}/5 类，改造不成立"

    if args.json:
        import json
        print(json.dumps(dict(pages=len(rows), identical=n_ident, negligible=n_neg,
                              local=n_local, ok=n_ok, missing=missing,
                              extra=extra, rows=rows, style=style_info,
                              style_ok=style_ok, sig_required=sig_required,
                              only_one=only_one, allow_color_only=args.allow_color_only,
                              style_layer=args.style),
                         ensure_ascii=False, indent=1))
    else:
        color = (not args.no_color) and sys.stdout.isatty()
        RED = "\033[31m" if color else ""
        YEL = "\033[33m" if color else ""
        GRN = "\033[32m" if color else ""
        DIM = "\033[2m" if color else ""
        OFF = "\033[0m" if color else ""

        print(f"基线 {before_dir}  →  改造后 {after_dir}")
        print(f"可比对 {len(rows)} 屏" + (f"，缺图 {len(missing)} 屏" if missing else ""))
        if only_one:
            print(f"{YEL}只比对 1 屏 —— 覆盖不足，不能据此宣称「全应用改造完成」{OFF}")
        print("─" * 66)
        label = {
            C_IDENT: (RED, "0.0%", "与改造前逐像素相同"),
            C_NEG: (RED, None, "几乎没变，肉眼不可辨"),
            C_LOCAL: (YEL, None, "只改了一小块（可能是导航栏/状态栏）"),
            C_OK: (GRN, None, "有实质改动"),
        }
        for r in rows:
            c, _, note = label[r["verdict"]]
            pct = f"{r['ratio']*100:.1f}%"
            extra_tag = "  [已缩放对齐]" if r["resized"] else ""
            print(f"  {c}{pad(r['verdict'], 10)}{OFF} {pad(r['key'], 22)} "
                  f"{pct:>6}   {note}{extra_tag}")

        if missing:
            print(f"\n  {YEL}缺少改造后截图{OFF}：" + "、".join(missing[:6])
                  + ("…" if len(missing) > 6 else ""))
        if extra:
            print(f"  {DIM}新增页面（不参与比对）：{len(extra)} 张{OFF}")

    # ---- M3E 签名（结论已在前面算好，这里只负责打印） ----
    if style_info:
        counts = style_info["counts"]
        screens = style_info["screens"]
        with_sig = style_info["with_sig"]
        got = style_info["got"]
        no_src = style_info.get("no_src", False)
        if not args.json:
            print("\n" + "─" * 66)
            print(f"风格签名（{STYLE_LABEL.get(args.style, args.style)}）：{got}/5 类")
            for name, n in counts.items():
                mark = "✓" if n else "✗"
                print(f"  {mark} {pad(name, 6)} {n:>3} 处")
            if screens:
                print(f"  含签名的界面文件：{with_sig}/{screens}")
            anti = style_info.get("anti", {})
            if anti:
                print("  反签名（出现即证伪）：")
                for name, n in anti.items():
                    print(f"  {'✗' if n else '✓'} {pad(name, 6)} {n:>3} 处")
            if got == 1:
                print(f"  只落在主题层 —— 这是「换了套色」，不是改了设计语言。")
            elif got < 3:
                print(f"  签名类别不足，界面层大概率仍是 MD3。")
            # 层选错了也会表现为「签名不足」。给一条旁证，别让人去改代码。
            if got < 3 and args.style != "linear" and style_info.get("src"):
                try:
                    _lc, _, _, _ = style_signatures(Path(style_info["src"]), "linear")
                except Exception:
                    _lc = {}
                if _lc.get("画布"):
                    print(f"  {YEL}提示：源码里有 Linear 画布色（#08090A）。"
                          f"如果这是 Linear 层，加 --style linear 重跑{OFF}")
        if not args.json and sig_note:
            print(f"  {RED}判定：{sig_note}{OFF}")
        elif not args.json and args.allow_color_only and got < 3:
            print(f"  {YEL}--allow-color-only 已启用：接受只换配色，证据里会记 color_only=true{OFF}")

    code = 0
    if n_ident or n_neg or missing:
        code = 3
    elif n_local:
        code = 1
    if only_one and code == 0:
        code = 1
    if not style_ok:
        code = 3

    if not args.json:
        print("─" * 66)
        pixel_bad = n_ident or n_neg
        if code == 3 and (pixel_bad or missing):
            bits = []
            if n_ident:
                bits.append(f"{n_ident} 屏逐像素没变")
            if n_neg:
                bits.append(f"{n_neg} 屏几乎没变")
            if missing:
                bits.append(f"{len(missing)} 屏没交改造后截图")
            print("结论：" + "、".join(bits) + "。这不是换风格，是换了个说法。")
        elif code == 3 and sig_note:
            print(f"结论：截图变了，但{sig_note}。")
        elif code == 1 and only_one:
            print("结论：只比对 1 屏 —— 覆盖不足，不能据此宣称「全应用改造完成」。"
                  "单页应用请显式加 --allow-single。")
        elif code == 1:
            print(f"结论：{n_local} 屏只改了局部。整屏改造不该只有导航栏或状态栏在动。")
        else:
            print(f"结论：{n_ok} 屏有实质改动，签名 {style_info['got']}/5 类。可以进入人工看图。")
        print(f"SUMMARY\tpages={len(rows)}\tidentical={n_ident}\tnegligible={n_neg}"
              f"\tlocal={n_local}\tok={n_ok}\tmissing={len(missing)}"
              f"\tonly_one={1 if only_one else 0}")
        print(f"STYLE_SUMMARY\tcategories={style_info['got']}"
              f"\tscreens={style_info['screens']}\twith_sig={style_info['with_sig']}"
              f"\tanti={style_info.get('anti_total', 0)}"
              f"\tno_src={1 if style_info.get('no_src') else 0}"
              f"\tcolor_only={1 if (args.allow_color_only and style_info['got'] < 3) else 0}")

    # ---- Markdown ----
    if args.md:
        lines = ["| 页面 | 像素变化 | 判定 | 说明 |", "|---|---|---|---|"]
        desc = {C_IDENT: "🔴 与改造前相同", C_NEG: "🔴 几乎没变",
                C_LOCAL: "🟡 只改局部", C_OK: "🟢 有实质改动"}
        for r in rows:
            lines.append(f"| `{r['key']}` | {r['ratio']*100:.1f}% | {desc[r['verdict']]} | "
                         f"{'尺寸已对齐' if r['resized'] else ''} |")
        if missing:
            lines.append(f"| 缺图 | — | 🔴 未重拍 | {'、'.join(missing)} |")
        Path(args.md).write_text("\n".join(lines) + "\n", encoding="utf-8")

    return code


if __name__ == "__main__":
    sys.exit(main())
