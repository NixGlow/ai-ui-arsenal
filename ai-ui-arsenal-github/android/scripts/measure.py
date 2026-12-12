#!/usr/bin/env python3
"""
像素级 UI 度量。

lint-ui.sh 查的是「代码写错了没有」（字面量 dp、禁用的动效 API）。
这个脚本查的是「画出来好不好看」——那些光看代码永远看不出来的东西：

  1. 焦点唯一性   一屏里最重的元素有几个？缩到 200px 还指得出重心吗？
  2. 轴线对齐     所有内容的左缘是不是落在同一个轴上？
  3. 纵向节奏     纵向间隙是不是只有两档？（三档 = 没对齐）
  4. 留白分布     内容是顶到一坨还是散在整屏？（空状态页尤其明显）
  5. 文字对比度   正文文字跟背景的对比度够不够 WCAG AA
  6. 色相预算     一屏出现了几种色相？超过 3 种就是「彩虹页」

用法：
    python3 measure.py app/build/ui-shots/*.png
    python3 measure.py app/build/ui-shots/
    python3 measure.py --dp-width 411 --dp-height 915 app/build/ui-shots/
    python3 measure.py --json app/build/ui-shots/        # 机器可读，给 ui-gate.sh 用
    python3 measure.py --compare before/ after/           # 改前改后对比

依赖：numpy, Pillow
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

# Pixel 7 逻辑尺寸，作为默认换算基准
DEFAULT_DP_WIDTH = 411.0
DEFAULT_DP_HEIGHT = 915.0


# ---------------------------------------------------------------- 颜色工具


def srgb_to_lin(c: np.ndarray) -> np.ndarray:
    """sRGB → 线性光。

    ⚠️ 入参必须是 **0-1**。传 0-255 会得到天文数字
    （白色 255 → 520021），这是本文件 v3.2 修掉的一个真 bug。
    """
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def rel_luminance(rgb: np.ndarray) -> float:
    """WCAG 相对亮度。

    入参是 **0-255 的 sRGB 值**（与本文件其余部分一致），内部归一化到 0-1。

    ── v3.2 修复（真 bug，之前是假绿灯）─────────────────────────────
    旧实现直接把 0-255 的值喂给 srgb_to_lin()，而那条公式要求 0-1，
    于是亮度被放大到 10^5 量级：
        白色 → 524947（真值 1.0）
        #1B1A22 on #F8F7FF → 205（真值 16.2）
        白字黑底 → 10498937（真值 21，WCAG 的物理上限）
    对比度上限被算成千万级，而 ui-gate.sh 的门槛是 **≥ 4.5**，
    所以「文字对比度」这条检查**从来没有也不可能触发**——
    哪怕正文和背景是同一个颜色，它也算「通过」。
    归一化后，白字黑底 = 21.0，与 WCAG 定义完全一致。
    """
    vals = np.asarray(rgb, dtype=float)[:3] / 255.0
    r, g, b = (srgb_to_lin(v) for v in vals)
    return float(0.2126 * r + 0.7152 * g + 0.0722 * b)


def contrast_ratio(fg: np.ndarray, bg: np.ndarray) -> float:
    l1, l2 = rel_luminance(fg), rel_luminance(bg)
    hi, lo = max(l1, l2), min(l1, l2)
    return (hi + 0.05) / (lo + 0.05)


def rgb_to_hsv(rgb: np.ndarray) -> float:
    r, g, b = rgb[:3]
    mx, mn = max(r, g, b), min(r, g, b)
    d = mx - mn
    if d == 0:
        return 0.0
    if mx == r:
        h = ((g - b) / d) % 6
    elif mx == g:
        h = (b - r) / d + 2
    else:
        h = (r - g) / d + 4
    return h * 60


# ---------------------------------------------------------------- 色相分族


def _significant_hue_buckets(buckets: np.ndarray, total_px: float) -> list[int]:
    """挑出**有意义的**色相桶。

    为什么需要这一步：JPEG 压缩噪点、抗锯齿边缘、彩色图标的高光，
    都会造出只有几十个像素的伪色相桶。旧实现不区分这些，
    一个 3 像素的桶就能独立成一个"色族"，
    于是好屏被判成 5~6 个色族 → ui-gate 的「色相族数 ≤ 3」误报。

    门槛取「全屏面积的 0.05%」，且不低于 8 像素：
      · 一块真正的强调色（哪怕只有一个小按钮）远高于此
      · ObtainX 那种整屏橄榄黄铺底（占比 39%）更是远远高于此
    """
    floor = max(8.0, total_px * 0.0005)
    return [i for i in range(12) if buckets[i] >= floor]


def _merge_hue_buckets(significant: list[int]) -> list[list[int]]:
    """把色相桶归并成色族：环形相邻（±30°）算同一族。

    环形很重要：桶 11（330-360°）和桶 0（0-30°）在色相环上是邻居，
    不该被当成两个色族。

    单链接（transitive closure）：A 和 B 相邻、B 和 C 相邻，
    则 A/B/C 属于同一族——这样真正连续的渐变不会碎成一堆族。

    返回：每个族是桶下标的有序列表。
    """
    if not significant:
        return []
    sig = set(significant)
    families: list[list[int]] = []
    seen: set[int] = set()
    for seed in sorted(sig):
        if seed in seen:
            continue
        fam = {seed}
        stack = [seed]
        while stack:
            i = stack.pop()
            for nb in ((i - 1) % 12, (i + 1) % 12):
                if nb in sig and nb not in fam:
                    fam.add(nb)
                    stack.append(nb)
        seen |= fam
        families.append(sorted(fam))
    return families


# ---------------------------------------------------------------- 区域分析


def _modal_color(px: np.ndarray) -> np.ndarray:
    """一组像素的代表色 = 出现最多的那个颜色桶的平均值。"""
    if len(px) == 0:
        return np.zeros(3, dtype=float)
    q = (px // 8).astype(np.int32)
    keys = q[:, 0] * 1024 + q[:, 1] * 32 + q[:, 2]
    vals, counts = np.unique(keys, return_counts=True)
    best = vals[np.argmax(counts)]
    return px[keys == best].mean(axis=0)


def dominant_bg(arr: np.ndarray) -> np.ndarray:
    """背景色 = 图像**四角**的代表色。

    历史：
      · v1 用「全图出现最多的颜色」→ 内容占 80% 时把内容当成背景，留白指标全失真。
      · v3.0 用「四周边缘一圈」→ **通栏色块会从左右边缘露出来**，
        于是色块被误判成背景（实测：一条贯穿左右的蓝色区块 → 背景被判成蓝色，
        蓝色区域全部不算内容，彩色占比、焦点、间隙三项指标同时失真）。

    现在按**四角**判定：移动端界面里页面背景几乎总是延伸到四角，
    而通栏色块（AppBar、彩色区块）通常不占满四个角。
    四角里取"多数派"；平票时取像素更多的那组；再平票取下方的角
    （底部背景比顶部稳定——顶部常常被 AppBar / 状态栏覆盖）。
    """
    h, w, _ = arr.shape
    band = max(2, min(h, w) // 40)
    corners = [
        arr[:band, :band, :3].reshape(-1, 3),          # 左上
        arr[:band, -band:, :3].reshape(-1, 3),         # 右上
        arr[-band:, :band, :3].reshape(-1, 3),         # 左下
        arr[-band:, -band:, :3].reshape(-1, 3),        # 右下
    ]
    reps = [_modal_color(c) for c in corners]

    # 把代表色量化后做多数投票
    q = np.stack([(np.round(r / 8).astype(np.int32)) for r in reps])
    keys = q[:, 0] * 1024 + q[:, 1] * 32 + q[:, 2]
    vals, counts = np.unique(keys, return_counts=True)
    best = vals[np.argmax(counts)]

    members = [i for i, k in enumerate(keys) if k == best]
    if len(members) == 2:
        # 平票：取像素更多的那一组
        sizes = [len(corners[i]) for i in members]
        if sizes[0] != sizes[1]:
            members = [members[int(np.argmax(sizes))]]
        else:
            # 再平票：优先取**下方**的角。
            # 理由：顶部常被 AppBar / 状态栏覆盖（颜色属于外壳，不是页面底），
            # 底部才是页面背景最稳定的地方。
            lower = [m for m in members if m >= 2]
            if lower:
                members = lower
            else:
                # 当前拿到的是上方那组 → 换成下方那组
                others = [i for i in range(4) if i not in members]
                members = others or members

    px = np.concatenate([corners[i] for i in members])
    return _modal_color(px)


def content_mask(arr: np.ndarray, bg: np.ndarray) -> np.ndarray:
    """内容 = 与背景差异超过阈值的像素。"""
    diff = np.abs(arr[:, :, :3].astype(float) - bg).sum(axis=2)
    return diff > 18


def row_profile(mask: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """返回每行的内容比例，以及内容段的起止行。"""
    prof = mask.sum(axis=1)
    rows = np.where(prof > 0)[0]
    return prof, rows


def segment_rows(rows: np.ndarray, gap: int) -> list[tuple[int, int]]:
    """把内容行按空隙切成段。"""
    if len(rows) == 0:
        return []
    segs: list[tuple[int, int]] = []
    start = prev = rows[0]
    for r in rows[1:]:
        if r - prev > gap:
            segs.append((start, prev))
            start = r
        prev = r
    segs.append((start, prev))
    return segs


def cluster_tiers(values: list[int], tolerance: int) -> list[list[int]]:
    """把一组数值按 ±tolerance 聚成簇，返回每簇的代表值。

    旧实现只拿第一档当基准做单点比较，遇到「有两档但第一档很偏」的情况会算错。
    这里改成真正的簇聚：每簇内所有值互相在 tolerance 内。
    """
    if not values:
        return []
    ordered = sorted(values)
    clusters: list[list[int]] = [[ordered[0]]]
    for v in ordered[1:]:
        if v - clusters[-1][-1] <= tolerance:
            clusters[-1].append(v)
        else:
            clusters.append([v])
    return clusters


# ------------------------------------------------------- 文字对比度（真做）


def text_contrast_ratio(
    arr: np.ndarray, mask: np.ndarray, bg: np.ndarray
) -> tuple[float, float]:
    """估算正文文字与背景的对比度。

    做法：
      1. 用边缘密度找「文字状」像素（文字是高频细节，图标/卡片是低频大块）。
      2. 把这些像素按亮度分成若干档。
      3. 取与背景对比最强的那一档（正文通常是最深/最亮的那档），
         用该档的代表色 vs 背景色算 WCAG 相对亮度比。

    返回 (ratio, 采样像素数)。ratio < 0 表示没找到可判定为文字的像素。
    这是近似值——它回答「正文对比度大致够不够」，不是逐字的 WCAG 认证。
    """
    if not mask.any():
        return -1.0, 0

    gray = arr[:, :, :3].mean(axis=2)

    # 边缘密度：Sobel 近似（相邻像素差的绝对值之和）
    gx = np.zeros_like(gray)
    gy = np.zeros_like(gray)
    gx[:, 1:-1] = gray[:, 2:] - gray[:, :-2]
    gy[1:-1, :] = gray[2:, :] - gray[:-2, :]
    edge = np.abs(gx) + np.abs(gy)

    # 文字像素：既要是内容，又要是高边缘密度
    text_like = mask & (edge > 24)
    # 去掉极端噪声点：孤立 1-2 像素不算文字
    if text_like.any():
        neigh = np.zeros_like(text_like)
        neigh[1:-1, 1:-1] = (
            text_like[:-2, 1:-1].astype(int)
            + text_like[2:, 1:-1]
            + text_like[1:-1, :-2]
            + text_like[1:-1, 2:]
        )
        text_like = text_like & (neigh >= 1)

    n_text = int(text_like.sum())
    if n_text < 40:  # 太少，判定不可靠
        return -1.0, n_text

    px = arr[:, :, :3][text_like]
    lum = np.array([rel_luminance(p) for p in px])

    # 按亮度分 4 档
    edges = np.percentile(lum, [25, 50, 75])
    bins = np.digitize(lum, edges)
    bg_lum = rel_luminance(bg)

    best_ratio = 0.0
    for b in range(4):
        sel = px[bins == b]
        if len(sel) < 12:
            continue
        rep = sel.mean(axis=0)
        ratio = contrast_ratio(rep, bg)
        # 正文通常是与背景反差最大的一档；若反差最大的是背景本身（同色），
        # 说明这档不是文字，跳过。
        if ratio > best_ratio:
            best_ratio = ratio

    if best_ratio <= 1.0:
        return -1.0, n_text
    return best_ratio, n_text


# ---------------------------------------------------------------- 主度量


def measure(path: Path, dp_width: float, dp_height: float) -> dict:
    img = Image.open(path).convert("RGB")
    arr = np.asarray(img).astype(float)
    h, w, _ = arr.shape

    bg = dominant_bg(arr)
    mask = content_mask(arr, bg)
    prof, rows = row_profile(mask)

    out: dict = {
        "file": path.name,
        "size": (w, h),
        "bg": tuple(int(v) for v in bg),
    }

    px_per_dp_w = w / dp_width
    px_per_dp_h = h / dp_height

    # 1. 内容边界与留白
    if len(rows):
        top, bottom = int(rows[0]), int(rows[-1])
        cols = np.where(mask.any(axis=0))[0]
        left, right = int(cols[0]), int(cols[-1])
    else:
        top = bottom = left = right = 0
    out["content_top_pct"] = round(top / h * 100, 1)
    out["content_bottom_pct"] = round(bottom / h * 100, 1)
    out["bottom_void_pct"] = round((h - bottom) / h * 100, 1)
    # 内容实际占屏高度的百分比 —— 区分"底部留白大"的两种情况：
    #   内容占 46% 屏高 + 底部留白 54%  → 短列表，正常，不该阻塞
    #   内容占 13% 屏高 + 底部留白 77%  → 内容被硬挪到中段，重心浮空，是病灶
    # 只看底部留白分不开这两者，必须配合内容高度。
    out["content_height_pct"] = round(out["content_bottom_pct"] - out["content_top_pct"], 1)

    # 1a. 内容面积占比（v3.9.5）——**判空的唯一可靠依据**
    #
    # 为什么不能只看 content_height_pct：
    #   一条 1px 高、贯穿全宽的横线，高度占比 0.1%，但面积也接近 0；
    #   反过来，一屏只有 3 个分散的小圆点，高度占比可能 80%，面积却不到 0.1%。
    #   前者会漏判、后者会误判。面积比 = 内容像素数 / 全屏像素数，
    #   是「这一屏到底画了多少东西」最直接的量。
    #
    # 历史 bug（v3.0 ~ v3.9.4）：measure.py 没有任何"空屏"指标，
    # ui-gate 的所有判据都是「越界才失败」，于是**零内容的屏没有任何指标越界**，
    # 输出「全部通过 ✅」。实测一张纯 #FAFAFA 的空白 PNG 拿到满分，
    # 一张只有 50×20 小方块的屏也拿到满分 —— 门禁给要消灭的东西打了最高分。
    out["content_area_pct"] = round(float(mask.sum()) / float(mask.size) * 100, 2)
    out["left_margin_px"] = left
    out["right_margin_px"] = w - 1 - right
    out["left_margin_dp"] = round(left / px_per_dp_w, 1)

    # 1b. 内容重心：整屏内容的视觉重心落在高度的百分之几
    #     与「底部空白」配合用，区分三种完全不同的情况：
    #
    #       A. 正常滚动列表：内容一路到底，底部空白 ≈0       → 没问题
    #       B. 居中空状态：上下留白对称（top ≈ bottom）       → 没问题
    #       C. 重心浮空：内容挤在上半屏，下半屏空着           → 病灶
    #
    #     只看「底部空白 %」会把 A 和 B 都误判成病；
    #     只看「重心 %」也会（短列表重心天然偏上）。
    #     真正能分开 A/B/C 的是**上下留白的不对称度**。
    if mask.any():
        row_weight = mask.sum(axis=1).astype(float)
        rows_idx = np.arange(h)
        centroid = float((rows_idx * row_weight).sum() / row_weight.sum())
        out["content_centroid_pct"] = round(centroid / h * 100, 1)
        # 顶部留白 = 内容起点之上的空白；底部留白 = 内容终点之下的空白
        top_void = top / h * 100
        out["top_void_pct"] = round(top_void, 1)
        out["void_asymmetry"] = round(out["bottom_void_pct"] - top_void, 1)
    else:
        out["content_centroid_pct"] = None
        out["top_void_pct"] = 0.0
        out["void_asymmetry"] = 0.0

    # 2. 焦点唯一性：把图缩到 200px 宽，看「最重的色块」有几个
    #    焦点分析在缩略图上做——它的语义就是「缩到 200px 还指得出重心吗」。
    #    通栏元素（AppBar）不参与：它是每屏都有的框架，不是「这一屏的主角」，
    #    把它算进焦点比会把所有界面的比值都压向 1。
    #
    #    权重 = 视觉显著量，而不是墨迹面积。
    #    旧算法按「面积」算，一块浅色 surfaceContainer 容器和一个深色 Hero
    #    谁面积大谁赢——但一整块平涂的浅色底在视觉上根本不重。
    #    改成「该段内每个像素与背景的色差之和」，深色 Hero 才会真的压过容器。
    small = np.asarray(
        Image.open(path).convert("RGB").resize((200, int(200 * h / w)))
    ).astype(float)
    s_bg = dominant_bg(small)
    s_mask = content_mask(small, s_bg)
    s_prof, s_rows = row_profile(s_mask)
    # ── v3.9.8：缩略图的切段阈值必须随缩放比换算 ──────────────────
    #
    # 旧实现写死 gap=6（缩略图 200px 宽）。这在 411dp 宽的手机屏上
    # 相当于 12.3dp —— 而 12dp 正是最常见的卡片间距（Material itemGap），
    # 于是**卡片堆的间隙在缩略图上被吞掉**，整屏被并成 1~3 段。
    #
    # 实测（411×915）：
    #   原图 6 段 → 缩略图 3 段（typical-ai）
    #   原图 19 段 → 缩略图 17 段（crafted）
    # 焦点块的切分精度随屏幕尺寸漂移：同一张设计稿，1080px 宽的截图
    # 和 411px 宽的截图会算出不同的 focus_blocks 和 focus_ratio。
    #
    # 改成按 dp 换算：阈值恒等于 4dp，与 full_segs 保持同一口径。
    small_scale = 200.0 / w                      # 缩略图 / 原图
    small_gap = max(2, int(round(px_per_dp_h * 4 * small_scale)))
    small_segs = segment_rows(s_rows, gap=small_gap)
    # 每个像素与背景的色差（显著度）
    s_salience = np.abs(small[:, :, :3] - s_bg).sum(axis=2)
    small_px_per_dp = px_per_dp_h * small_scale
    weights = []
    for a, b in small_segs:
        block = s_mask[a : b + 1]
        cols = np.where(block.any(axis=0))[0]
        seg_width = int(cols[-1] - cols[0]) if len(cols) else 0
        seg_h_dp = (b - a) / small_px_per_dp
        # ── v3.9.8：通栏 ≠ 一律跳过 ────────────────────────────────
        #
        # 「通栏跳过」的原始意图是排除 **AppBar / 顶栏 / 通栏 Divider**：
        # 它们是每屏都有的框架，不是这一屏的主角。
        #
        # 但通栏的**大块**恰恰是 Hero 的标准形态（整行大图、整行 Banner、
        # 整行数据卡）。把它跳掉，等于把真正的主角从候选里删了。
        #
        # 实测（typical-ai，411×915）：
        #   头图   宽 96.8%  高 214dp  显著 13.91M  ← 被跳过
        #   卡片×4 宽 90.5%  高  80dp  显著  1.0~1.2M
        # 头图的显著量是卡片的 12 倍，这一屏明明有主角，
        # 跳过它之后剩下的四张等重卡片算出焦点比 1.12 → 误判「没有主角」。
        #
        # 区分：AppBar 的高度有上限（M3 顶栏 64dp，Large 顶栏 152dp）。
        # 超过 96dp 的通栏块不可能是框架，必须参与焦点比较。
        if seg_width > small.shape[1] * 0.92 and seg_h_dp <= 96.0:
            continue  # 通栏且矮 → 框架（AppBar / Divider），跳过
        # 视觉显著量 = 该段内所有内容像素的色差总和
        weights.append(float(s_salience[a : b + 1][block].sum()))
    weights.sort(reverse=True)
    out["focus_blocks"] = len(weights)
    if weights:
        total = sum(weights)
        out["focus_top1_pct"] = round(weights[0] / total * 100, 1)
        out["focus_top2_pct"] = round(weights[1] / total * 100, 1) if len(weights) > 1 else 0.0
        out["focus_ratio"] = (
            round(weights[0] / weights[1], 2)
            if len(weights) > 1 and weights[1]
            else 999.0
        )

    # 3/4. 纵向节奏与左缘轴线：这两项量的是真实像素，必须在原分辨率上切段。
    #    旧实现把缩略图的段号拿去索引原图 mask，段与段完全对不上，
    #    导致间隙档数和轴线档数算的是不相干的东西。
    full_segs = segment_rows(rows, gap=max(2, int(px_per_dp_h * 4)))

    # 2b. 剔除「右侧悬浮件」。
    #
    # FAB、顶栏右侧的图标、尾部的小徽章——这些元素：
    #   - 是**右对齐**的，不是左对齐内容，没有「左缘轴线」可言
    #   - 上下都是空的，它和相邻内容之间的间隙不是「节奏」，是「空白」
    # 把它们算进去，会凭空多出两档间隙和一个轴线档位。
    #
    # 判定要同时满足两条（缺一不可，否则会误伤正文）：
    #   a. 窄：宽度 < 内容宽度的 25%
    #   b. 靠右：左缘在内容轴线右侧 30% 以外
    seg_geom = []
    for a, b in full_segs:
        block = mask[a : b + 1]
        cols = np.where(block.any(axis=0))[0]
        if not len(cols):
            seg_geom.append(None)
            continue
        seg_geom.append((int(cols[0]), int(cols[-1])))

    widths = [g[1] - g[0] for g in seg_geom if g]
    content_w = max(widths) if widths else w
    axis_min_all = min([g[0] for g in seg_geom if g], default=0)

    def _is_right_float(g):
        if g is None:
            return False
        left, right = g
        if (right - left) > content_w * 0.25:
            return False
        return left > axis_min_all + content_w * 0.30

    flow_segs = [
        (a, b)
        for (a, b), g in zip(full_segs, seg_geom)
        if not _is_right_float(g)
    ]

    # 3. 纵向节奏：内容段之间的间隙分几档
    #    聚类容差必须与分辨率无关：旧实现用固定 ±3px，在 1080px 宽的图上
    #    相当于 ±1.3dp，把 30dp / 47dp / 51dp 这种「同一档的不同留白」
    #    拆成三档。改为「±2dp 与中位数的 25%，取大者」。
    gaps = []
    for i in range(1, len(flow_segs)):
        g = flow_segs[i][0] - flow_segs[i - 1][1] - 1
        if g > 2:
            gaps.append(g)
    if gaps:
        uniq = sorted(set(gaps))
        out["gap_tiers"] = len(uniq)
        out["gap_values_dp"] = [round(g / px_per_dp_h, 1) for g in uniq[:8]]
        median = sorted(gaps)[len(gaps) // 2]
        tol = max(int(px_per_dp_h * 2), int(median * 0.25))
        out["gap_effective_tiers"] = len(cluster_tiers(uniq, tol))
        # 大洞检测：最大的那个间隙是不是远超其他间隙。
        # 这是「节奏散」最刺眼的形态——中间空一大块。
        # 用「最大值 / 中位数」而不是绝对值，才能跨屏幕尺寸比较。
        max_gap_dp = max(gaps) / px_per_dp_h
        med_gap_dp = median / px_per_dp_h
        out["gap_max_dp"] = round(max_gap_dp, 1)
        out["gap_median_dp"] = round(med_gap_dp, 1)
        out["gap_outlier_ratio"] = (
            round(max_gap_dp / med_gap_dp, 2) if med_gap_dp > 0 else 999.0
        )

        # ── v3.9.8：把「散」和「分层」分开 ────────────────────────────
        #
        # gap_effective_tiers ≤3 这条判据在奖励**均质**：
        # 满屏 margin-bottom:12px 的卡片堆拿到 1~2 档（满分），
        # 而有语义分层的界面（组内 8 / 行间 13 / 组间 24 / CTA 前留白）
        # 拿到 4 档，被判「节奏不统一，看着散」。
        #
        # 实测对照（411×915）：
        #   典型 AI 页（紫渐变 + emoji + 等距卡片堆）  间隙 2 档 → 通过 ✅
        #   认真设计页（黑白 / 单焦点 / 列表分组）    间隙 4 档 → FAIL ❌
        # 门禁把克制判成了散。
        #
        # 怎么在像素上分开「散」和「分层」？试过三种，只有一种成立：
        #
        #   ✗ 档数多少            —— 分层和散都可能 3~4 档
        #   ✗ 档位单调递增        —— 分组列表天然回落（组标题 27dp → 组内行 14dp），
        #                            认真设计页有 3 次回落，被误判
        #   ✓ **单例档**（只出现 1 次的档）—— 这才是「随手写」的指纹：
        #       分层：每档都被反复使用（同一层级有多行）
        #       散：  一堆只出现一次的孤立值
        #
        # 五页对照实测（去首尾边界留白后）：
        #   bad-random  6 档 / 单例 5  → 真散   ✅ 抓住
        #   bad-hole    2 档 / 单例 1  + 离群 15.83 → 真洞 ✅ 抓住
        #   good-layered 3 档 / 单例 0 → 分层   ✅ 放行
        #   good-two     2 档 / 单例 0 → 分层   ✅ 放行
        #   good-uniform 1 档 / 单例 0 → 等距   ✅ 放行
        #
        # 必须**排除首尾两个间隙**：顶部留白和底部 CTA 前的留白
        # 天然是孤立的（只用一次），但它们是边界，不是节奏。
        # 认真设计页去首尾后从「4 档单例 2」变成「2 档单例 0」。
        body_gaps = gaps[1:-1] if len(gaps) > 2 else gaps
        out["gap_body_tiers"] = 0
        out["gap_body_singletons"] = 0
        out["gap_body_samples"] = len(body_gaps)
        # 样本量下限：**只有 1~2 个间隙时，「复用」这个概念不成立**。
        #
        # 空状态页（图标 + 一句说明 + 一个按钮）只有 2~3 个间隙，
        # 每一档天然只出现一次 —— 这不是「随手写」，是**没有可复用的机会**。
        # 本包自己的 golden-empty.png（空状态靶子）实测：
        #   全间隙 [32, 19, 4] → body 2 档 / 单例 2 → 旧实现判 FAIL ❌
        # 6 个以上间隙才有统计意义；不足时记 None，门禁走 undef（不能算通过，
        # 但也不阻塞）—— 与 focus_ratio 的 allow_no_sample 同一处理。
        MIN_GAP_SAMPLES = 6
        if len(body_gaps) >= MIN_GAP_SAMPLES:
            b_uniq = sorted(set(body_gaps))
            b_med = sorted(body_gaps)[len(body_gaps) // 2]
            b_tol = max(int(px_per_dp_h * 2), int(b_med * 0.25))
            b_clusters = cluster_tiers(b_uniq, b_tol)
            b_tier = {v: i for i, c in enumerate(b_clusters) for v in c}
            b_reuse = [0] * len(b_clusters)
            for g in body_gaps:
                b_reuse[b_tier[g]] += 1
            out["gap_body_tiers"] = len(b_clusters)
            out["gap_body_singletons"] = sum(1 for r in b_reuse if r == 1)
            out["gap_body_reuse"] = b_reuse
        else:
            out["gap_body_singletons"] = None
            out["gap_body_reuse"] = []
        out["gap_body_values_dp"] = [
            round(g / px_per_dp_h, 1) for g in sorted(set(body_gaps))[:8]
        ]

        # ── v3.9.8：底部固定 CTA 前的留白不是「中间的大洞」 ──────────
        #
        # gap_outlier_ratio 抓的是「中间空一大块」。
        # 但底部悬浮按钮（bottom bar / FAB / 固定 CTA）上方天然有一大段留白，
        # 那是**故意的呼吸空间**，不是病灶。
        #
        # 实测：认真设计页末间隙 291dp / 中位 17dp → 离群比 17.1，被判 FAIL。
        # 判据分不出「大洞在中间」和「留白在末尾」。
        #
        # 区分条件（三条同时成立才算末尾固定操作区）：
        #   a. 这个大间隙是**最后一个**间隙
        #   b. 它下面那一块贴近屏幕底部（末尾留白 < 屏高 8%）
        #   c. 那一块是「操作区」形态：宽（>60% 屏宽）且矮（<80dp）
        # 只满足 a+b 不够 —— 一个贴底的正文段落上方有大留白，仍是病灶。
        last_gap = gaps[-1] if gaps else 0
        tail_void_dp = (h - 1 - flow_segs[-1][1]) / px_per_dp_h if flow_segs else 0.0
        a_seg, b_seg = flow_segs[-1] if flow_segs else (0, 0)
        blk = mask[a_seg : b_seg + 1]
        bcols = np.where(blk.any(axis=0))[0]
        blk_w_pct = (bcols[-1] - bcols[0]) / w * 100 if len(bcols) else 0.0
        blk_h_dp = (b_seg - a_seg) / px_per_dp_h
        is_tail_cta = (
            len(gaps) >= 2
            and last_gap / max(median, 1) >= 3.0
            and tail_void_dp < dp_height * 0.08
            and blk_w_pct > 60.0
            and blk_h_dp < 80.0
        )
        out["tail_cta_detected"] = bool(is_tail_cta)
        out["tail_void_dp"] = round(tail_void_dp, 1)
        if is_tail_cta:
            # 剔除末尾 CTA 留白后重算离群比 —— 这才是「中间有没有洞」
            body = gaps[:-1]
            body_med = sorted(body)[len(body) // 2] if body else 0
            out["gap_outlier_ratio_body"] = (
                round(max(body) / body_med, 2) if body_med > 0 else 0.0
            )
        else:
            out["gap_outlier_ratio_body"] = out["gap_outlier_ratio"]
    else:
        out["gap_tiers"] = 0
        out["gap_effective_tiers"] = 0
        out["gap_values_dp"] = []
        out["gap_max_dp"] = 0.0
        out["gap_median_dp"] = 0.0
        out["gap_outlier_ratio"] = 0.0
        out["gap_body_tiers"] = 0
        out["gap_body_singletons"] = None
        out["gap_body_reuse"] = []
        out["gap_body_samples"] = 0
        out["gap_body_values_dp"] = []
        out["tail_cta_detected"] = False
        out["tail_void_dp"] = 0.0
        out["gap_outlier_ratio_body"] = 0.0

    # 4. 左缘轴线：内容块左缘的分布（簇聚，不是只看第一档）
    #    排除两类：
    #      a. 满宽元素（AppBar、通栏 Divider）——本来就是通栏的
    #      b. 水平居中的元素（空状态、纯提示文案、单按钮对话框）
    #         —— composition-recipe 明确允许居中的三种例外
    #    判定「居中」需要两个条件同时成立：
    #         - 该块的中心接近屏幕中点
    #         - 且它的左缘明显不在轴上（在轴的右边很远）
    #      只看中心会误判：一个左对齐但很宽的块，中心也接近屏幕中点。
    raw_cols: list[int] = []
    for a, b in flow_segs:
        block = mask[a : b + 1]
        cols = np.where(block.any(axis=0))[0]
        if not len(cols):
            continue
        seg_width = int(cols[-1] - cols[0])
        if seg_width > w * 0.92:
            continue  # 通栏，跳过
        raw_cols.append(int(cols[0]))

    axis_min = min(raw_cols) if raw_cols else 0
    seg_cols = []
    for a, b in flow_segs:
        block = mask[a : b + 1]
        cols = np.where(block.any(axis=0))[0]
        if not len(cols):
            continue
        seg_width = int(cols[-1] - cols[0])
        if seg_width > w * 0.92:
            continue
        left = int(cols[0])
        seg_center = (left + int(cols[-1])) / 2
        center_dev = abs(seg_center - w / 2) / (w / 2)
        off_axis = left > axis_min + w * 0.15
        if center_dev < 0.08 and off_axis:
            continue  # 居中元素，跳过
        seg_cols.append(left)
    if seg_cols:
        uniq = sorted(set(seg_cols))
        # 容差同样与分辨率无关：字形左侧留白（side bearing）会带来 2~5px 的
        # 视觉偏差，按 dp 换算更合理
        tol_px = max(int(px_per_dp_w * 3), 4)
        clusters = cluster_tiers(seg_cols, tol_px)
        out["left_edges_px"] = [int(np.median(c)) for c in clusters][:10]
        out["left_axis_tiers"] = len(clusters)
        # 页面留白按「非通栏内容」算，通栏顶栏不应该把留白算成 0
        out["left_margin_px"] = min(seg_cols)
        out["left_margin_dp"] = round(min(seg_cols) / px_per_dp_w, 1)
    else:
        out["left_edges_px"] = []
        out["left_axis_tiers"] = 0

    # 5. 色相预算：把所有「有彩色」的像素按色相分桶
    #
    # ── v3.9.7 修精度：文字抗锯齿的彩边不是「彩色」 ──────────────
    # 只判 sat > 40 会把 Chromium / ClearType 的子像素抗锯齿边缘算进来。
    # 实测一张 1040×900 的桌面页（靛蓝按钮只占 1%），
    # 灰字边缘的淡蓝 (209,236,250) 累积出 9000+ 像素、伪造出一个 180° 色族，
    # 于是「色相族 ≤ 3」凭空少一格配额。
    #
    # 抗锯齿彩边的共同特征：**很亮、很淡**。真实强调色相反。
    #   淡蓝 (209,236,250)  sat=41  rel=0.16  → 彩边
    #   靛蓝 (79,70,229)    sat=159 rel=0.69  → 强调色
    # 加一道相对饱和度（sat / max）门槛 0.25，只过滤「亮而灰」的像素，
    # 对真实的浅彩强调色（如 #7CC4FA，rel=0.50）无影响。
    px_rgb = arr[:, :, :3].astype(np.int16)
    sat = px_rgb.max(axis=2) - px_rgb.min(axis=2)
    vmax = px_rgb.max(axis=2).astype(np.float32)
    rel_sat = sat.astype(np.float32) / np.maximum(vmax, 1.0)
    color_px = (sat > 40) & (rel_sat > 0.25) & mask

    # 5a. 画面彩色占比 —— 「中性阶为主」这条准入条件的量化。
    #
    # 参考图准入要求「画面 85% 以上是低饱和中性色」，
    # 反过来说：彩色像素占比 ≤ 15%。超了 = 这屏不是"中性打底、强调点缀"。
    #
    # 注意这里统计的是**内容像素**里的彩色部分，
    # tinted 容器（surfaceContainer 带一点点蓝，饱和度低于阈值）不算。
    total_px = float(w * h)
    out["chromatic_area_pct"] = (
        round(int(color_px.sum()) / total_px * 100, 1) if total_px > 0 else 0.0
    )
    hues = []
    for px in arr[color_px]:
        hues.append(rgb_to_hsv(px))
    if hues:
        hues_arr = np.array(hues)
        buckets = np.zeros(12)
        for hh in hues_arr:
            buckets[int(hh // 30) % 12] += 1

        # ── v3.2 修复（真 bug，之前是假绿灯 + 假红灯）──────────────────
        # 旧的归并逻辑写回的是**原区间**而不是并集：
        #     merged[j] = (lo, hi)      # ← 应该是 (min(lo,i), max(hi,i))
        # 于是每个"被相邻桶吸收"的桶，它的像素被**直接丢弃**。
        #
        # 用 ACSIDE 深色首页实测（1080x2388）：
        #     桶 7（210-240°，真正的靛蓝强调色）= 26959 px
        #     但桶 7 被桶 6 吸收后凭空消失 →
        #     accent_area_pct = 0.0%（真值 1.0%）
        #     accent_hue = 120°（真值 210°）
        #     hue_families = 6（真值 1）
        #
        # 后果是双向的：
        #   · 「强调色面积 ≤ 10%」这条硬约束**从来没生效过**（永远算成 0）
        #   · 「色相族数 ≤ 3」对好屏**误报彩虹页**（好屏被判 5~6 族）
        #
        # 现在：先按像素量滤掉噪点桶，再做**环形单链接**归并，
        # 并且任何桶的像素都计入它所属的族，绝不丢弃。
        significant = _significant_hue_buckets(buckets, total_px)
        fams = _merge_hue_buckets(significant)
        out["hue_families"] = len(fams)
        out["hue_family_detail"] = [
            {
                # 族起点（环形区间的起点）
                "hue": f[0] * 30,
                # 族内像素最多的那个桶 = 这一族真正的代表色相
                "peak_hue": max(f, key=lambda i: buckets[i]) * 30,
                "pixels": int(sum(buckets[i] for i in range(12) if i in f)),
            }
            for f in fams
        ]
        # 强调色面积占比：最大的那个饱和色族占全屏多少。
        #
        # 这是「强调色面积 ≤ 10%」这条硬约束的落地。
        # 色族 = 相邻色相桶（±30° 内算同一族），低饱和像素已在上一步被滤掉，
        # 所以 tinted 容器（surfaceContainer 带一点蓝）不会误算成强调色。
        total_px = float(w * h)
        if total_px > 0:
            biggest = max(
                (sum(buckets[i] for i in range(12) if i in f) for f in fams),
                default=0,
            )
            out["accent_area_pct"] = round(biggest / total_px * 100, 1)
            # 取面积最大的那个族作为强调色色相。
            # 旧写法用 `== biggest` 反查，两族面积相等时永远取不到，
            # 会静默返回 None。
            biggest_fam = max(
                fams,
                key=lambda f: sum(buckets[i] for i in range(12) if i in f),
                default=None,
            )
            # 用族内**峰值桶**的色相，而不是族起点：
            # 一族可能是 [0,1,2]，起点的 0° 并不代表它长什么样，
            # 真正占面积最多的可能是桶 2（60°）。
            out["accent_hue"] = (
                max(biggest_fam, key=lambda i: buckets[i]) * 30
                if biggest_fam is not None
                else None
            )
        else:
            out["accent_area_pct"] = 0.0
            out["accent_hue"] = None
    else:
        out["hue_families"] = 0
        out["hue_family_detail"] = []
        out["accent_area_pct"] = 0.0
        out["accent_hue"] = None

    # 6. 文字对比度（真做 WCAG 近似）
    ratio, n_text = text_contrast_ratio(arr, mask, bg)
    out["text_contrast_ratio"] = round(ratio, 2) if ratio >= 0 else None
    out["text_pixels"] = n_text

    return out


def fmt(d: dict) -> str:
    lines = [f"── {d['file']}  ({d['size'][0]}x{d['size'][1]})"]
    lines.append(
        f"   内容区      上 {d['content_top_pct']}%  下 {d['content_bottom_pct']}%"
        f"   底部空白 {d['bottom_void_pct']}%"
    )
    lines.append(
        f"   左右留白    左 {d['left_margin_dp']}dp   右 {d['right_margin_px']}px"
    )
    lines.append(
        f"   焦点        块数 {d['focus_blocks']}  Top1 {d.get('focus_top1_pct', 0)}%"
        f"  Top2 {d.get('focus_top2_pct', 0)}%  比值 {d.get('focus_ratio', '-')}"
    )
    lines.append(
        f"   内容面积    {d.get('content_area_pct', '-')}%  (判空下限 0.8%；"
        f"低于它 = 这一屏几乎没画东西)"
    )
    lines.append(
        f"   纵向节奏    间隙档数 {d['gap_effective_tiers']}  实测 {d['gap_values_dp']}"
    )
    # v3.9.8：分层 vs 散。旧判据只看档数，会把有语义的分层判成「散」。
    sing = d.get("gap_body_singletons")
    if sing is None:
        lines.append(
            f"   节奏分层    间隙样本 {d.get('gap_body_samples', 0)} 个 < 6"
            f"  → 不判定（空状态 / 短屏没有可复用的机会）"
        )
    else:
        lines.append(
            f"   节奏分层    去首尾 {d.get('gap_body_tiers', 0)} 档"
            f"  单例档 {sing}"
            f"  复用 {d.get('gap_body_reuse', [])}"
            f"   (单例 ≥2 = 随手写的散；0 = 每档都被反复使用)"
        )
    if d.get("tail_cta_detected"):
        lines.append(
            f"   末尾操作区  已识别（下方 {d.get('tail_void_dp', 0)}dp 贴底）"
            f"  → 中段离群比 {d.get('gap_outlier_ratio_body', 0)}"
            f"（原 {d['gap_outlier_ratio']}，含 CTA 前留白）"
        )
    lines.append(f"   左缘轴线    {d['left_axis_tiers']} 档  {d['left_edges_px']}")
    lines.append(
        f"   画面彩色占比 {d.get('chromatic_area_pct', 0)}%  (要求 ≤ 15%)"
    )
    lines.append(
        f"   强调色面积  {d.get('accent_area_pct', 0)}%  (参考 ≤ 10%)"
    )
    lines.append(
        f"   色相预算    {d['hue_families']} 族  "
        + ", ".join(f"{h['hue']}°×{h['pixels']}" for h in d["hue_family_detail"])
    )
    tc = d.get("text_contrast_ratio")
    tc_s = f"{tc}:1  ({d.get('text_pixels', 0)} 文字像素)" if tc else "未能判定"
    lines.append(f"   文字对比度  {tc_s}")
    return "\n".join(lines)


def collect(paths: list[str], dp_width: float, dp_height: float) -> list[dict]:
    files: list[Path] = []
    for a in paths:
        p = Path(a)
        if p.is_dir():
            files.extend(sorted(p.glob("*.png")))
        else:
            files.append(p)
    return [measure(f, dp_width, dp_height) for f in files]


def main() -> None:
    ap = argparse.ArgumentParser(
        description="像素级 UI 度量（焦点/轴线/节奏/留白/对比度/色相）"
    )
    ap.add_argument("paths", nargs="*", help="PNG 文件或目录")
    ap.add_argument("--dp-width", type=float, default=DEFAULT_DP_WIDTH,
                    help=f"参考设备逻辑宽度（dp），默认 {DEFAULT_DP_WIDTH}")
    ap.add_argument("--dp-height", type=float, default=DEFAULT_DP_HEIGHT,
                    help=f"参考设备逻辑高度（dp），默认 {DEFAULT_DP_HEIGHT}")
    ap.add_argument("--json", action="store_true", help="输出 JSON（给 ui-gate.sh 用）")
    ap.add_argument("--compare", nargs=2, metavar=("BEFORE", "AFTER"),
                    help="对比两个目录的度量")
    args = ap.parse_args()

    if not args.paths and not args.compare:
        print(__doc__)
        return

    if args.compare:
        before_dir, after_dir = args.compare
        b = collect([before_dir], args.dp_width, args.dp_height)
        a = collect([after_dir], args.dp_width, args.dp_height)
        by_name = {d["file"]: d for d in b}
        print(f"{'文件':<28} {'指标':<16} {'改前':>10} {'改后':>10}")
        print("─" * 68)
        for d in a:
            old = by_name.get(d["file"])
            if not old:
                continue
            for key, label in [
                ("focus_ratio", "焦点比"),
                ("gap_effective_tiers", "间隙档数"),
                ("left_axis_tiers", "左缘档数"),
                ("bottom_void_pct", "底部空白%"),
                ("hue_families", "色相族"),
            ]:
                ov = old.get(key, "-")
                nv = d.get(key, "-")
                mark = "  →" if ov != nv else ""
                print(f"{d['file']:<28} {label:<16} {str(ov):>10} {str(nv):>10}{mark}")
            print()
        return

    results = collect(args.paths, args.dp_width, args.dp_height)
    if args.json:
        print(json.dumps(results, ensure_ascii=False, indent=2))
        return
    for d in results:
        print(fmt(d))
        print()


if __name__ == "__main__":
    main()
