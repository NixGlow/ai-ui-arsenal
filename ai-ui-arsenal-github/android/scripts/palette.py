#!/usr/bin/env python3
"""
人格色板生成器 + WCAG 对比度校验。

Personality.kt 里的 4 套色板是手写的：改一个主色要连带改 33 个角色，
而且「on 色够不够黑/够不够白」全靠肉眼。这个脚本补两件事：

  1. 生成   给一个 seed 色，按 OKLCH 的 tone 思路产出整套 33 个颜色角色
            （浅色/深色各一套），on* 自动推到 WCAG AA 4.5:1。
  2. 校验   解析 Personality.kt 里的四套色板，逐对算对比度，不达标就报出来。

用法：
    python3 palette.py --seed '#4D5C95' --mode light --report
    python3 palette.py --preset orange --style vibrant --mode dark --pure-black --emit kotlin
    python3 palette.py --seed '#4D5C95' --surface-tint 60 --report
    python3 palette.py --check android/designsystem/Personality.kt
    python3 palette.py --self-test

四种 style：tonal（默认）/ neutral / vibrant / expressive。
surface-tint 控制主色对卡片与表面的着色强度（0-100）；pure-black 只影响深色。

依赖：仅 Python 3 标准库。
"""
from __future__ import annotations

import argparse
import contextlib
import io
import math
import re
import sys
from pathlib import Path

# ---------------------------------------------------------------- 角色

# 顺序与 PersonalityColors data class 完全一致，emit 时按这个顺序输出。
ROLES = [
    "primary", "onPrimary", "primaryContainer", "onPrimaryContainer",
    "secondary", "onSecondary", "secondaryContainer", "onSecondaryContainer",
    "tertiary", "onTertiary", "tertiaryContainer", "onTertiaryContainer",
    "background", "onBackground", "surface", "onSurface",
    "surfaceVariant", "onSurfaceVariant",
    "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer",
    "surfaceContainerHigh", "surfaceContainerHighest",
    "outline", "outlineVariant", "scrim",
    "inverseSurface", "inverseOnSurface", "inversePrimary",
    "error", "onError", "errorContainer", "onErrorContainer",
]

# 会被"表面着色强度"影响的角色。inverseSurface 不参与：
# 它在浅色下是深底、深色下是浅底，跟着主色走会破坏反色语义。
SURFACE_ROLES = (
    "background", "surface", "surfaceVariant",
    "surfaceContainerLowest", "surfaceContainerLow", "surfaceContainer",
    "surfaceContainerHigh", "surfaceContainerHighest",
)

# Material You 的四种 palette style。差异只在 chroma 倍率与次/第三色相。
PALETTE_STYLES = ("tonal", "neutral", "vibrant", "expressive")
STYLE_LABELS = {
    "tonal": "色调斑点（默认）",
    "neutral": "中性（内容优先）",
    "vibrant": "鲜艳（消费/营销）",
    "expressive": "表现力（强个性）",
}

# 截图里那四个强调色来源，直接当 seed 用。
PRESETS = {
    "blue": "#2D6BDF",
    "green": "#2E9E4F",
    "orange": "#F59E0B",
    "purple": "#8E44AD",
}

# 60-30-10 的角色归属。只表达"建议面积"，不是像素测量。
PROPORTION_GROUPS = (
    ("60% 主背景", ("background", "surface", "surfaceContainerLow", "surfaceContainer")),
    ("30% 支撑层", ("surfaceContainerHigh", "surfaceContainerHighest",
                    "surfaceVariant", "secondaryContainer", "tertiaryContainer")),
    ("10% 强调", ("primary", "primaryContainer", "error", "errorContainer")),
)

# (前景, 背景, 最低对比度)。生成后的自动校正和 --check 共用这一张表。
PAIRS = [
    ("primary", "onPrimary", 4.5),
    ("primaryContainer", "onPrimaryContainer", 4.5),
    ("secondary", "onSecondary", 4.5),
    ("secondaryContainer", "onSecondaryContainer", 4.5),
    ("tertiary", "onTertiary", 4.5),
    ("tertiaryContainer", "onTertiaryContainer", 4.5),
    ("error", "onError", 4.5),
    ("errorContainer", "onErrorContainer", 4.5),
    ("background", "onBackground", 4.5),
    ("surface", "onSurface", 4.5),
    ("surfaceVariant", "onSurfaceVariant", 4.5),
    ("inverseSurface", "inverseOnSurface", 4.5),
    ("outline", "surface", 3.0),
]


# ---------------------------------------------------------------- 颜色转换


def parse_hex(value: str) -> tuple[float, float, float]:
    """#RRGGBB / #AARRGGBB → 0-1 的 sRGB 三元组（有 alpha 就丢掉）。"""
    s = value.strip().lstrip("#")
    if len(s) == 8:
        s = s[2:]
    if len(s) != 6:
        raise ValueError(f"不是合法的 #RRGGBB：{value}")
    return tuple(int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4))  # type: ignore[return-value]


def to_hex(rgb) -> str:
    """0-1 的 sRGB 三元组 → #RRGGBB，越界值先夹到 0-255。"""
    return "#" + "".join(f"{max(0, min(255, int(round(c * 255)))):02X}" for c in rgb)


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def linear_to_srgb(c: float) -> float:
    return c * 12.92 if c <= 0.0031308 else 1.055 * (c ** (1 / 2.4)) - 0.055


def linear_rgb_to_oklab(rgb) -> tuple[float, float, float]:
    """线性 sRGB → OKLab（Björn Ottosson 的矩阵）。"""
    r, g, b = rgb
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l_, m_, s_ = (v ** (1 / 3) for v in (l, m, s))
    return (
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_,
    )


def oklab_to_linear_rgb(lab) -> tuple[float, float, float]:
    L, a, b = lab
    l_ = L + 0.3963377774 * a + 0.2158037573 * b
    m_ = L - 0.1055613458 * a - 0.0638541728 * b
    s_ = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_ ** 3, m_ ** 3, s_ ** 3
    return (
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    )


def hex_to_oklch(value: str) -> tuple[float, float, float]:
    """#RRGGBB → (L, C, H)，H 为 0-360 度。"""
    lin = tuple(srgb_to_linear(c) for c in parse_hex(value))
    L, a, b = linear_rgb_to_oklab(lin)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


def oklch_to_linear(L: float, C: float, H: float):
    a = C * math.cos(math.radians(H))
    b = C * math.sin(math.radians(H))
    return oklab_to_linear_rgb((L, a, b))


def oklch_to_hex(L: float, C: float, H: float) -> str:
    """OKLCH → #RRGGBB。超出 sRGB 色域时二分降低 chroma，不硬裁通道。"""
    L = max(0.0, min(1.0, L))
    C = max(0.0, C)

    def in_gamut(chroma: float) -> bool:
        return all(-1e-7 <= v <= 1 + 1e-7 for v in oklch_to_linear(L, chroma, H))

    if not in_gamut(C):
        lo, hi = 0.0, C
        for _ in range(28):
            mid = (lo + hi) / 2
            if in_gamut(mid):
                lo = mid
            else:
                hi = mid
        C = lo
    return to_hex(linear_to_srgb(v) for v in oklch_to_linear(L, C, H))


# ---------------------------------------------------------------- WCAG


def wcag_luminance(value: str) -> float:
    r, g, b = (srgb_to_linear(c) for c in parse_hex(value))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast_ratio(a: str, b: str) -> float:
    la, lb = wcag_luminance(a), wcag_luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def tone_to_L(tone: float) -> float:
    """M3 的 tone 是 CIE L*（0-100），折算到 OKLab 的 L（0-1）。

    不能直接 tone/100：深色端会掉得太狠（tone 8 会变成 #020202）。
    按 L* → Y → cbrt(Y) 折算，浅色/深色两端都贴近 M3 的实际取值。
    """
    if tone <= 8:
        y = tone / 903.3
    else:
        y = ((tone + 16) / 116) ** 3
    return y ** (1 / 3)


# ---------------------------------------------------------------- 生成


def _style_factors(style: str) -> tuple[float, float, float, float, float, float]:
    """(主色倍率, 次色倍率, 第三色倍率, 次色相偏, 第三色相偏, 中性色倍率)。"""
    return {
        "tonal":      (1.00, 0.45, 0.70,   0,   0, 1.00),
        "neutral":    (0.55, 0.25, 0.35,   0,   0, 0.55),
        "vibrant":    (1.30, 0.75, 1.00,   0,   0, 1.15),
        "expressive": (1.20, 0.85, 1.05, -25,  40, 1.25),
    }[style]


def _specs(C: float, H: float, mode: str,
           style: str = "tonal") -> dict[str, tuple[float, float, float]]:
    """角色 → (tone, chroma, hue)。

    四种 palette style 只改 chroma 倍率与次/第三色相；
    tone 表不动，所以明暗层级和对比度骨架保持一致。
    """
    pm, sm, tm, dh2, dh3, nm = _style_factors(style)
    N = 0.012 * nm
    C1 = min(0.22, C * pm)
    C2 = min(0.22, C * sm)
    C3 = min(0.22, C * tm)
    H2 = (H + dh2) % 360
    H3 = (H + dh3) % 360
    if mode == "light":
        return {
            "primary": (45, C1, H),
            "onPrimary": (100, 0.0, H),
            "primaryContainer": (90, C1 * 0.25, H),
            "onPrimaryContainer": (15, C1 * 0.50, H),
            "secondary": (45, C2, H2),
            "onSecondary": (100, 0.0, H2),
            "secondaryContainer": (90, C2 * 0.33, H2),
            "onSecondaryContainer": (15, C2 * 0.45, H2),
            "tertiary": (42, C3, H3),
            "onTertiary": (100, 0.0, H3),
            "tertiaryContainer": (91, C3 * 0.28, H3),
            "onTertiaryContainer": (15, C3 * 0.55, H3),
            "background": (98, N, H),
            "onBackground": (14, N, H),
            "surface": (98, N, H),
            "onSurface": (14, N, H),
            "surfaceVariant": (90, N, H),
            "onSurfaceVariant": (32, N, H),
            "surfaceContainerLowest": (100, N, H),
            "surfaceContainerLow": (96, N, H),
            "surfaceContainer": (94, N, H),
            "surfaceContainerHigh": (92, N, H),
            "surfaceContainerHighest": (90, N, H),
            "outline": (52, N, H),
            "outlineVariant": (82, N, H),
            "scrim": (0, 0.0, H),
            "inverseSurface": (20, N, H),
            "inverseOnSurface": (92, N, H),
            "inversePrimary": (80, C1, H),
            "error": (45, 0.15, 27),
            "onError": (100, 0.0, 27),
            "errorContainer": (90, 0.05, 27),
            "onErrorContainer": (20, 0.06, 27),
        }
    return {
        "primary": (80, C1, H),
        "onPrimary": (20, C1 * 0.50, H),
        "primaryContainer": (30, C1 * 0.80, H),
        "onPrimaryContainer": (90, C1 * 0.30, H),
        "secondary": (78, C2 * 0.89, H2),
        "onSecondary": (20, C2 * 0.78, H2),
        "secondaryContainer": (30, C2 * 0.55, H2),
        "onSecondaryContainer": (88, C2 * 0.44, H2),
        "tertiary": (76, C3 * 0.86, H3),
        "onTertiary": (20, C3 * 0.67, H3),
        "tertiaryContainer": (30, C3 * 0.57, H3),
        "onTertiaryContainer": (88, C3 * 0.43, H3),
        "background": (8, N, H),
        "onBackground": (92, N, H),
        "surface": (8, N, H),
        "onSurface": (92, N, H),
        "surfaceVariant": (15, N, H),
        "onSurfaceVariant": (74, N, H),
        "surfaceContainerLowest": (4, N, H),
        "surfaceContainerLow": (10, N, H),
        "surfaceContainer": (13, N, H),
        "surfaceContainerHigh": (16, N, H),
        "surfaceContainerHighest": (19, N, H),
        "outline": (62, N, H),
        "outlineVariant": (32, N, H),
        "scrim": (0, 0.0, H),
        "inverseSurface": (90, N, H),
        "inverseOnSurface": (20, N, H),
        "inversePrimary": (42, C1, H),
        "error": (78, 0.14, 27),
        "onError": (20, 0.08, 27),
        "errorContainer": (32, 0.10, 27),
        "onErrorContainer": (90, 0.04, 27),
    }


def ensure_contrast(bg: str, fg: str, target: float) -> str:
    """把 fg 沿 OKLCH 的 L 轴推向黑或白，直到与 bg 达标；到不了就取最好的一档。"""
    if contrast_ratio(bg, fg) >= target:
        return fg
    L, C, H = hex_to_oklch(fg)
    # 哪一端能拿到更大对比度就往哪端走
    goal = 0.0 if contrast_ratio(bg, "#000000") >= contrast_ratio(bg, "#FFFFFF") else 1.0
    best, best_ratio = fg, contrast_ratio(bg, fg)
    for i in range(1, 101):
        cand = oklch_to_hex(L + (goal - L) * i / 100.0, C, H)
        ratio = contrast_ratio(bg, cand)
        if ratio > best_ratio:
            best, best_ratio = cand, ratio
        if ratio >= target:
            return cand
    return best


def build_palette(seed: str, mode: str, style: str = "tonal",
                  surface_tint: int = 0, pure_black: bool = False) -> dict[str, str]:
    """seed → 33 个角色。

    style         四种 Material You 调色板风格
    surface_tint  0-100，主色对卡片/表面的着色强度
    pure_black    深色模式是否用纯黑底（浅色模式忽略）
    """
    _, seed_c, hue = hex_to_oklch(seed)
    chroma = max(0.06, min(0.16, seed_c))
    specs = _specs(chroma, hue, mode, style)
    if set(specs) != set(ROLES):
        raise AssertionError("角色表与 PersonalityColors 不一致")

    colors = {
        role: oklch_to_hex(tone_to_L(tone), c, h)
        for role, (tone, c, h) in specs.items()
    }

    # 表面着色：只动表面角色的 chroma 与轻微明度，结构色/文字色不动。
    # 浅色往下压一点、深色往上提一点，否则近白/近黑的表面吃不下 chroma。
    if surface_tint > 0:
        t = max(0, min(100, surface_tint)) / 100
        target_c = 0.012 + (min(0.20, chroma * 1.20) - 0.012) * t
        l_shift = (-0.03 if mode == "light" else 0.03) * t
        for role in SURFACE_ROLES:
            L, _, _ = hex_to_oklch(colors[role])
            colors[role] = oklch_to_hex(
                max(0.0, min(1.0, L + l_shift)), target_c, hue
            )

    # 纯黑深色：把"表面"压到真黑，容器仍保留 5~22 的微差，避免全黑糊成一块。
    if pure_black and mode == "dark":
        colors["background"] = "#000000"
        colors["surface"] = "#000000"
        colors["surfaceContainerLowest"] = "#000000"
        colors["surfaceContainerLow"] = "#050505"
        colors["surfaceContainer"] = "#0A0A0A"
        colors["surfaceContainerHigh"] = "#101010"
        colors["surfaceContainerHighest"] = "#161616"

    # 只校正 on*（含 inverseOnSurface），容器/描边是设计值，不硬挪
    for bg, fg, target in PAIRS:
        if fg.startswith("on") or fg == "inverseOnSurface":
            colors[fg] = ensure_contrast(colors[bg], colors[fg], target)
    return colors


# ---------------------------------------------------------------- 输出


def print_role_table(colors: dict[str, str]) -> None:
    print(f"{'角色':<24}{'hex':<10}{'L':>7}{'C':>7}{'H':>8}")
    for role in ROLES:
        L, C, H = hex_to_oklch(colors[role])
        print(f"{role:<24}{colors[role]:<10}{L:>7.3f}{C:>7.3f}{H:>8.1f}")


def print_pair_table(colors: dict[str, str]) -> bool:
    """打印成对校验表，返回是否全部通过（缺角色算失败）。"""
    print(f"{'角色对':<42}{'对比度':>8}  结果")
    all_pass = True
    for fg, bg, target in PAIRS:
        name = f"{fg}/{bg}"
        if fg not in colors or bg not in colors:
            print(f"{name:<42}{'-':>8}  FAIL (缺角色)")
            all_pass = False
            continue
        ratio = contrast_ratio(colors[fg], colors[bg])
        ok = ratio >= target
        all_pass &= ok
        print(f"{name:<42}{ratio:>8.2f}  {'PASS' if ok else 'FAIL'} (≥{target})")
    return all_pass


def print_proportion(colors: dict[str, str]) -> None:
    """打印 60-30-10 面积建议。百分比是用法预算，不是像素测量。"""
    print("60-30-10 面积建议（不是像素测量）")
    for label, roles in PROPORTION_GROUPS:
        avg_c = sum(hex_to_oklch(colors[r])[1] for r in roles) / len(roles)
        print(f"  {label:<12} 平均 chroma {avg_c:.3f}  {' / '.join(roles)}")
    print("  ↑ ui-gate 只硬卡「强调色 ≤10%」；60/30 的分配靠界面判断，不靠脚本。")


def emit_kotlin(colors: dict[str, str], seed: str, mode: str, name: str,
                style: str = "tonal", surface_tint: int = 0,
                pure_black: bool = False) -> None:
    label = "浅色" if mode == "light" else "深色"
    extras = [f"style {style}"]
    if surface_tint:
        extras.append(f"surfaceTint {surface_tint}%")
    if pure_black and mode == "dark":
        extras.append("pureBlack")
    print(f"// {name} · {label} · seed {seed.upper()} · {' · '.join(extras)} · 由 palette.py 生成")
    print("PersonalityColors(")
    for role in ROLES:
        h = colors[role].lstrip("#")
        if len(h) == 8:          # 兼容 #AARRGGBB
            h = h[2:]
        print(f"    {role} = Color(0xFF{h.upper()}),")
    print(")")


# ---------------------------------------------------------------- --check

FUNC_LABELS = {
    "toolLightColors": "Tool Light",
    "toolDarkColors": "Tool Dark",
    "classicLightColors": "Classic Light",
    "classicDarkColors": "Classic Dark",
}

COLOR_RE = re.compile(
    r"(\w+)\s*=\s*(?:Color\(0x([0-9A-Fa-f]{8})\)|Color\.(White|Black))"
)


def parse_colors(body: str) -> dict[str, str]:
    """从构造器参数里抓 `角色 = Color(0xFFRRGGBB)` / Color.White / Color.Black。"""
    colors = {}
    for m in COLOR_RE.finditer(body):
        role, hex8, named = m.group(1), m.group(2), m.group(3)
        if hex8:
            colors[role] = "#" + hex8[2:].upper()
        else:
            colors[role] = "#FFFFFF" if named == "White" else "#000000"
    return colors


def check_file(path: str) -> int:
    text = Path(path).read_text(encoding="utf-8")
    all_pass = True
    for fn, label in FUNC_LABELS.items():
        m = re.search(
            r"fun\s+" + fn + r"\(\)\s*=\s*PersonalityColors\((.*?)\n\)",
            text,
            re.S,
        )
        print(f"\n=== {label} ===")
        if not m:
            print(f"未找到 {fn}()")
            all_pass = False
            continue
        colors = parse_colors(m.group(1))
        missing = [r for r in ROLES if r not in colors]
        print(f"解析到 {len(colors)}/33 个角色" + (f"，缺：{', '.join(missing)}" if missing else ""))
        ok = print_pair_table(colors)
        all_pass &= ok and not missing
    print("\n结论：" + ("全部通过" if all_pass else "存在不达标项"))
    return 0 if all_pass else 1


# ---------------------------------------------------------------- 自测


def self_test() -> bool:
    checks: list[tuple[str, bool, str]] = []

    def ok(name: str, cond: bool, detail: str = "") -> None:
        checks.append((name, cond, detail))

    # 对比度基准
    r = contrast_ratio("#FFFFFF", "#000000")
    ok("白/黑对比度 = 21.0", abs(r - 21.0) < 1e-6, f"{r:.6f}")
    r = contrast_ratio("#4D5C95", "#4D5C95")
    ok("同色对比度 = 1.0", abs(r - 1.0) < 1e-9, f"{r:.6f}")
    r = contrast_ratio("#1A1A1A", "#FAFAFA")
    ok("#1A1A1A on #FAFAFA ≈ 16.7", abs(r - 16.7) < 0.1, f"{r:.2f}")

    # 转换往返（允许 ±1/255 的取整误差）
    for h in ("#4D5C95", "#FFFFFF", "#000000", "#DC2626", "#B6C6FF", "#2E7D32"):
        back = oklch_to_hex(*hex_to_oklch(h))
        diff = max(abs(a - b) for a, b in zip(parse_hex(h), parse_hex(back)))
        ok(f"OKLCH 往返 {h}", diff <= 1 / 255 + 1e-9, f"→ {back}")

    # 生成的浅色/深色全部成对通过
    for seed in ("#4D5C95", "#2563EB", "#2E7D32"):
        for mode in ("light", "dark"):
            colors = build_palette(seed, mode)
            ok(f"{seed} {mode} 角色数 33", len(colors) == 33, str(len(colors)))
            fails = [
                f"{fg}/{bg}"
                for fg, bg, target in PAIRS
                if contrast_ratio(colors[fg], colors[bg]) < target
            ]
            ok(f"{seed} {mode} 成对校验", not fails, ", ".join(fails))

    # 四种 palette style 都不能破坏对比度骨架
    for style in PALETTE_STYLES:
        for mode in ("light", "dark"):
            colors = build_palette("#4D5C95", mode, style=style)
            fails = [
                f"{fg}/{bg}"
                for fg, bg, target in PAIRS
                if contrast_ratio(colors[fg], colors[bg]) < target
            ]
            ok(f"{style} {mode} 角色数 33", len(colors) == 33, str(len(colors)))
            ok(f"{style} {mode} 成对校验", not fails, ", ".join(fails))

    # style 的 chroma 排序：neutral < tonal < vibrant
    c_of = lambda c: hex_to_oklch(c["primary"])[1]
    c_neutral = c_of(build_palette("#4D5C95", "light", style="neutral"))
    c_tonal = c_of(build_palette("#4D5C95", "light", style="tonal"))
    c_vibrant = c_of(build_palette("#4D5C95", "light", style="vibrant"))
    ok("chroma 排序 neutral < tonal < vibrant",
       c_neutral < c_tonal < c_vibrant,
       f"{c_neutral:.3f} / {c_tonal:.3f} / {c_vibrant:.3f}")

    # 纯黑与表面着色
    black = build_palette("#4D5C95", "dark", pure_black=True)
    ok("纯黑深色 background = #000000", black["background"] == "#000000",
       black["background"])
    ok("纯黑深色容器仍有微差", black["surfaceContainer"] != black["background"])
    t0 = build_palette("#4D5C95", "light", surface_tint=0)
    t100 = build_palette("#4D5C95", "light", surface_tint=100)
    ok("表面着色 100 比 0 更有色",
       hex_to_oklch(t100["surface"])[1] > hex_to_oklch(t0["surface"])[1],
       f"{hex_to_oklch(t0['surface'])[1]:.4f} → {hex_to_oklch(t100['surface'])[1]:.4f}")

    # 60-30-10 分组不能重叠，否则面积建议会重复计数
    grouped = [r for _, roles in PROPORTION_GROUPS for r in roles]
    ok("60-30-10 角色分组不重复", len(grouped) == len(set(grouped)))

    # emit 必须带不透明 alpha：Color(0xRRGGBB) 在 Compose 里是透明色
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        emit_kotlin(build_palette("#4D5C95", "light"), "#4D5C95", "light", "Test")
    ok("emit Kotlin 全是不透明 ARGB", buf.getvalue().count("Color(0xFF") == 33)

    for name, cond, detail in checks:
        line = f"[{'PASS' if cond else 'FAIL'}] {name}"
        if detail and not cond:
            line += f" — {detail}"
        print(line)
    passed = sum(1 for _, c, _ in checks if c)
    print(f"\n{passed}/{len(checks)} 项通过")
    return passed == len(checks)


# ---------------------------------------------------------------- CLI


def main(argv=None) -> int:
    p = argparse.ArgumentParser(
        description="Material 3 人格色板生成器与 WCAG 对比度校验",
    )
    p.add_argument("--seed", help="主色种子，如 '#4D5C95'")
    p.add_argument("--preset", choices=tuple(PRESETS), help="快捷种子：blue/green/orange/purple")
    p.add_argument("--mode", choices=("light", "dark"), default="light")
    p.add_argument("--style", choices=PALETTE_STYLES, default="tonal",
                   help="Material You 调色板风格（默认 tonal）")
    p.add_argument("--surface-tint", type=int, default=0, metavar="0-100",
                   help="主色对卡片/表面的着色强度，0=中性，100=最强")
    p.add_argument("--pure-black", action="store_true",
                   help="深色模式使用纯黑背景（浅色模式忽略）")
    p.add_argument("--name", default="Personality", help="只用于注释/打印")
    p.add_argument("--emit", choices=("kotlin",), help="输出可直接粘贴的 Kotlin 代码块")
    p.add_argument("--report", action="store_true", help="打印角色表 + 对比度校验 + 60-30-10")
    p.add_argument("--check", metavar="PERSONALITY_KT", help="校验 Personality.kt 里的四套色板")
    p.add_argument("--self-test", action="store_true", help="跑内置断言")
    args = p.parse_args(argv)

    if args.self_test:
        return 0 if self_test() else 1
    if args.check:
        return check_file(args.check)

    if not (0 <= args.surface_tint <= 100):
        p.error("--surface-tint 必须在 0-100 之间")

    seed = args.seed or (PRESETS[args.preset] if args.preset else None)
    if not seed:
        p.error("需要 --seed 或 --preset（或 --check / --self-test）")

    colors = build_palette(
        seed, args.mode, args.style, args.surface_tint, args.pure_black
    )
    if args.emit == "kotlin":
        emit_kotlin(colors, seed, args.mode, args.name,
                    args.style, args.surface_tint, args.pure_black)
        return 0

    label = "浅色" if args.mode == "light" else "深色"
    style_label = STYLE_LABELS[args.style]
    extras = [f"style {style_label}"]
    if args.surface_tint:
        extras.append(f"surface tint {args.surface_tint}%")
    if args.pure_black and args.mode == "dark":
        extras.append("pure black")
    print(f"\n{args.name} · {label} · seed {seed.upper()} · {' · '.join(extras)}\n")
    print_role_table(colors)
    print()
    print_proportion(colors)
    print()
    return 0 if print_pair_table(colors) else 1


if __name__ == "__main__":
    sys.exit(main())
