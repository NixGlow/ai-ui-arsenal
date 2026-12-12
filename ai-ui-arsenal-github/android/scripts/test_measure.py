#!/usr/bin/env python3
"""
measure.py 自测：用构造图像验证每个指标算的是不是它声称的东西。

不依赖任何真实项目，纯 numpy/Pillow。跑法：
    python3 android/scripts/test_measure.py
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import measure as M  # noqa: E402

# v3.2：测试产物写到**系统临时目录**，不再写进 kit 里。
# 旧实现写 android/build/measure-test/，跑一次自测就在包里留下 18 张 PNG，
# 打包时会被一起压进 zip（白占空间，还让人以为那是素材）。
import tempfile

TMP = Path(tempfile.gettempdir()) / "ai-ui-arsenal-measure-test"
TMP.mkdir(parents=True, exist_ok=True)

W, H = 411, 915  # 逻辑 dp，1px = 1dp，便于心算

BG = (250, 250, 250)
FAILURES: list[str] = []


def blank() -> np.ndarray:
    return np.full((H, W, 3), np.array(BG, dtype=float), dtype=float)


def rect(arr, x0, y0, x1, y1, color=(40, 40, 40)) -> None:
    arr[y0:y1, x0:x1] = color


def save(arr, name) -> Path:
    p = TMP / name
    Image.fromarray(arr.astype(np.uint8)).save(p)
    return p


def check(label: str, got, want, tol: float | None = None) -> None:
    ok = (
        abs(float(got) - float(want)) <= tol
        if tol is not None
        else got == want
    )
    status = "ok" if ok else "FAIL"
    if not ok:
        FAILURES.append(f"{label}: got={got} want={want}")
    print(f"  [{status}] {label}: got={got} want={want}")


# --------------------------------------------------------------- 用例 1：焦点

def case_focus():
    """两个面积悬殊的块 → 焦点比应该远大于 1。"""
    print("\n[1] 焦点比")
    arr = blank()
    rect(arr, 20, 100, 390, 400)          # 大块
    rect(arr, 20, 500, 120, 560)          # 小块
    d = M.measure(save(arr, "focus.png"), W, H)
    check("focus_ratio 明显 > 1", d["focus_ratio"] > 2.0, True)
    check("focus_blocks", d["focus_blocks"], 2)

    # 反例：两个等大块 → 焦点比应该接近 1
    arr = blank()
    rect(arr, 20, 100, 390, 260)
    rect(arr, 20, 400, 390, 560)
    d2 = M.measure(save(arr, "focus_flat.png"), W, H)
    check("等大两块的焦点比 ≈ 1", d2["focus_ratio"] < 1.6, True)


# --------------------------------------------------------------- 用例 2：轴线

def case_axis():
    """两个块左缘不同 → 档数应为 2；左缘相同 → 档数应为 1。

    注意：度量会排除「水平居中」的块（居中是规范允许的例外）。
    所以测试块必须明显偏左，否则会被当成居中元素排除掉。
    """
    print("\n[2] 左缘轴线（簇聚）")
    arr = blank()
    rect(arr, 20, 100, 380, 200)   # 偏左，不居中
    rect(arr, 60, 300, 380, 400)   # 左缘偏 40px
    d = M.measure(save(arr, "axis2.png"), W, H)
    check("两个不同左缘 → 2 档", d["left_axis_tiers"], 2)

    arr = blank()
    rect(arr, 20, 100, 380, 200)
    rect(arr, 20, 300, 380, 400)   # 同左缘
    d = M.measure(save(arr, "axis1.png"), W, H)
    check("同一左缘 → 1 档", d["left_axis_tiers"], 1)

    # 旧实现会在这里出错：第一档偏 2px，后续两档分别偏 20 / 40px
    # 簇聚应该给出 2 档（左缘 20/60 一簇，140 一簇）
    arr = blank()
    rect(arr, 20, 100, 380, 200)
    rect(arr, 22, 300, 380, 400)
    rect(arr, 60, 500, 380, 600)
    d = M.measure(save(arr, "axis_cluster.png"), W, H)
    check("近距簇聚 → 2 档", d["left_axis_tiers"], 2)

    # 通栏元素（AppBar）不参与轴线统计 —— 否则门禁永远不达标
    arr = blank()
    rect(arr, 0, 0, W, 90)          # 通栏顶栏
    rect(arr, 20, 150, 380, 250)    # Hero，左缘 20
    rect(arr, 20, 320, 380, 380)    # 列表，左缘 20
    d = M.measure(save(arr, "axis_bleed.png"), W, H)
    check("通栏顶栏被排除后仍是 1 档", d["left_axis_tiers"], 1)

    # 居中元素（空状态/纯提示/单按钮）不参与轴线统计
    arr = blank()
    rect(arr, 20, 100, 380, 200)    # 偏左内容
    rect(arr, 160, 400, 250, 500)   # 居中块
    d = M.measure(save(arr, "axis_center.png"), W, H)
    check("居中块被排除后仍是 1 档", d["left_axis_tiers"], 1)


# --------------------------------------------------------------- 用例 3：节奏

def case_gaps():
    """间隔 24dp / 48dp 两档 → 2 档；三档 → 3 档。"""
    print("\n[3] 纵向节奏")
    arr = blank()
    rect(arr, 20, 100, 390, 200)   # 段1
    rect(arr, 20, 224, 390, 324)   # 段2，间隔 24
    rect(arr, 20, 372, 390, 472)   # 段3，间隔 48
    d = M.measure(save(arr, "gaps2.png"), W, H)
    check("两档节奏 → 2", d["gap_effective_tiers"], 2)

    arr = blank()
    rect(arr, 20, 100, 390, 200)
    rect(arr, 20, 224, 390, 324)
    rect(arr, 20, 372, 390, 472)
    rect(arr, 20, 548, 390, 648)
    d = M.measure(save(arr, "gaps3.png"), W, H)
    check("三档节奏 → 3", d["gap_effective_tiers"], 3)


# --------------------------------------------------------------- 用例 4：留白

def case_void():
    """内容只占上半屏 → 底部空白应该接近 50%。"""
    print("\n[4] 底部留白")
    arr = blank()
    rect(arr, 20, 50, 390, 400)
    d = M.measure(save(arr, "void.png"), W, H)
    check("底部空白 ≈ 56%", d["bottom_void_pct"], 56.2, tol=1.5)

    arr = blank()
    rect(arr, 20, 50, 390, 860)
    d = M.measure(save(arr, "full.png"), W, H)
    check("满屏内容 → 底部空白 ≈ 6%", d["bottom_void_pct"], 6.0, tol=1.5)


# ------------------------------------------------------- 用例 5：文字对比度

def case_contrast():
    """深色文字 + 浅底 → 高对比；浅灰文字 + 浅底 → 低对比。

    这是旧版恒为 0 的那项，必须真的算出来。
    """
    print("\n[5] 文字对比度")

    def text_page(text_rgb, bg_rgb):
        a = np.full((H, W, 3), np.array(bg_rgb, dtype=float), dtype=float)
        # 画若干行「文字」：小块模拟字的笔画密度
        for row in range(0, H - 30, 40):
            for col in range(20, W - 20, 12):
                a[row : row + 14, col : col + 8] = np.array(text_rgb, dtype=float)
        return a

    # 深字浅底：#1A1A1A on #FAFAFA → 对比度应 ≈ 16
    d = M.measure(save(text_page((26, 26, 26), (250, 250, 250)), "c_dark.png"), W, H)
    ratio = d["text_contrast_ratio"]
    check("深字浅底 判定出对比度", ratio is not None, True)
    check("深字浅底 对比度 > 10", (ratio or 0) > 10.0, True)
    check("深字浅底 文字像素被采样到", d["text_pixels"] > 500, True)

    # 浅灰字浅底：#BEBEBE on #FAFAFA → 对比度 ≈ 1.7，远低于 AA
    d2 = M.measure(save(text_page((190, 190, 190), (250, 250, 250)), "c_light.png"), W, H)
    r2 = d2["text_contrast_ratio"]
    check("浅灰字判定出对比度", r2 is not None, True)
    check("浅灰字 对比度 < 4.5 (不达 AA)", (r2 or 99) < 4.5, True)

    # 空白页：没有文字 → 应该明确返回 None，而不是编一个数
    d3 = M.measure(save(blank(), "c_none.png"), W, H)
    check("无内容页不编造对比度", d3["text_contrast_ratio"], None)


# --------------------------------------------------------------- 用例 6：色相

def case_hue():
    """同色相两个块 → 1 族；三色相 → 3 族。"""
    print("\n[6] 色相族")
    arr = blank()
    rect(arr, 20, 100, 390, 200, (220, 40, 40))
    rect(arr, 20, 300, 390, 400, (230, 60, 50))   # 同红系
    d = M.measure(save(arr, "hue1.png"), W, H)
    check("同色系 → 1 族", d["hue_families"], 1)

    arr = blank()
    rect(arr, 20, 100, 390, 200, (220, 40, 40))
    rect(arr, 20, 300, 390, 400, (40, 200, 60))   # 绿
    rect(arr, 20, 500, 390, 600, (50, 60, 220))   # 蓝
    d = M.measure(save(arr, "hue3.png"), W, H)
    check("三色相 → 3 族", d["hue_families"], 3)


# ------------------------------------------------- 用例 6b：v3.2 修掉的两个真 bug


def case_bugfix_regression():
    """v3.2 修掉的两个真 bug —— 必须永远钉死。

    ① rel_luminance 拿 0-255 的值喂了只接受 0-1 的 srgb_to_lin()，
       亮度被放大 10^5 倍，对比度上限 21 被算成千万级，
       ui-gate 的「文字对比度 ≥ 4.5」从此永远不会触发。
    ② 色相归并写回原区间而不是并集，被吸收的桶像素凭空消失，
       accent_area_pct 恒为 0（强调色面积规则形同虚设），
       hue_families 又被噪点桶撑高，好屏误报彩虹页。
    """
    print("\n[6b] v3.2 bug 回归")

    # ① WCAG 对比度必须落在物理上限 21 之内
    white = np.array((255, 255, 255), dtype=float)
    black = np.array((0, 0, 0), dtype=float)
    check("白字黑底 = 21.0 (WCAG 上限)",
          round(M.contrast_ratio(white, black), 2), 21.0, tol=0.01)
    check("白字黑底不超过 21",
          M.contrast_ratio(white, black) <= 21.001, True)
    # #1A1A1A on #FAFAFA 的真实 WCAG 对比度 ≈ 16.7
    check("深字浅底 ≈ 16.7",
          round(M.contrast_ratio(np.array((26, 26, 26), dtype=float),
                                 np.array((250, 250, 250), dtype=float)), 1),
          16.7, tol=0.2)
    check("rel_luminance(白) = 1.0",
          round(M.rel_luminance(white), 4), 1.0, tol=0.0001)
    check("rel_luminance(黑) = 0.0",
          round(M.rel_luminance(black), 4), 0.0, tol=0.0001)

    # ② 强调色面积不能被归并逻辑吃掉
    arr = blank()
    # 一块靛蓝强调色，占屏约 8%
    rect(arr, 20, 100, 390, 200, (77, 92, 149))
    d = M.measure(save(arr, "bug_accent.png"), W, H)
    check("强调色面积 > 0 (不被归并吃掉)", d["accent_area_pct"] > 0, True)
    # 370x100 = 37000 px / (411x915 = 376065) = 9.84%
    check("强调色面积 ≈ 9.8%",
          d["accent_area_pct"], 9.8, tol=0.4)
    check("强调色色相 = 210° (靛蓝)", d["accent_hue"], 210)
    check("单色相屏 → 1 族", d["hue_families"], 1)


# ------------------------------------------------- 用例 6c：抗锯齿彩边

def case_aa_fringe():
    """文字抗锯齿的彩边不该伪造色族（v3.9.7）。

    真实场景：Chromium 的 LCD 子像素抗锯齿会在灰字边缘留下淡蓝像素
    (209,236,250)，sat=41 刚过「有彩色」门槛，一张 1040×900 的页面上
    能累积出 9000+ 个，凭空多出一个 180° 色族。

    后果不是「好看不好看」，是**配额被偷走**：
    「色相族 ≤ 3」本来是给「主色 + 一个辅助 + 一个语义色」留的，
    被噪声占掉一格，真实的第三个颜色就会被判超标。
    """
    print("\n[6c] 抗锯齿彩边")
    arr = blank()
    # 沿文字轮廓散布的淡蓝彩边：亮而淡，相对饱和度 0.16
    for y in range(100, 300, 4):
        for x in range(20, 380, 4):
            arr[y, x] = (209, 236, 250)
    d = M.measure(save(arr, "aa_fringe.png"), W, H)
    check("只有彩边的页面彩色占比 ≈ 0", d["chromatic_area_pct"] < 0.2, True)
    check("只有彩边 → 0 族", d["hue_families"], 0)

    # 再加一块真实强调色，彩边不该额外贡献一个色族
    rect(arr, 20, 400, 390, 500, (79, 70, 229))
    d = M.measure(save(arr, "aa_fringe2.png"), W, H)
    check("彩边不伪造色族", d["hue_families"], 1)
    check("真实强调色仍被认出", d["accent_hue"], 240)


# --------------------------------------------------------------- 用例 7：参数

def case_params():
    """dp 换算必须随 --dp-width 变，而不是写死 411。"""
    print("\n[7] 设备参数")
    arr = blank()
    rect(arr, 41, 100, 390, 200)   # 左缘 41px
    p = save(arr, "param.png")
    d = M.measure(p, 411, 915)
    check("411dp 宽度下左缘 = 41dp", d["left_margin_dp"], 41.0, tol=0.2)
    # 同一张 411px 宽的图，若声明设备宽 822dp，则 1px = 0.5dp，左缘 41px = 82dp
    d2 = M.measure(p, 822, 915)
    check("822dp 宽度下左缘 = 82dp", d2["left_margin_dp"], 82.0, tol=0.2)


# ------------------------------------------------- 用例 9：分层 vs 散（v3.9.8）


def case_layered_vs_scattered() -> None:
    """v3.9.8：门禁曾把「有语义的分层」判成「散」。

    旧判据 `gap_effective_tiers ≤ 3` 奖励均质：
      等距卡片堆（满屏 margin:12px）  → 1~2 档 → 通过
      组内 8 / 行间 13 / 组间 24 分层 → 4 档   → FAIL「节奏不统一」

    新判据看**单例档**（去首尾边界留白后，只出现 1 次的档）：
      分层 → 每档都被反复使用，单例 0
      散   → 一堆只用一次的孤立值，单例 ≥2
    """
    print("\n[9] 分层 vs 散（v3.9.8 判据方向）")

    # ── 散：9 个互不相同的间距值 ──────────────────────────────────
    arr = blank()
    y = 60
    for gap in (9, 31, 13, 47, 5, 22, 38, 11, 26):
        rect(arr, 20, y, 391, y + 40)
        y += 40 + gap
    d = M.measure(save(arr, "scattered.png"), W, H)
    check("散：孤立档 ≥2", d["gap_body_singletons"] >= 2, True)
    check("散：旧判据(档数≤3)会漏掉它", d["gap_effective_tiers"] > 3, True)

    # ── 分层：3 档，每档反复使用 ─────────────────────────────────
    # 序列要保证**去首尾后**每档都出现 ≥2 次，否则会被判孤立档。
    # 8dp×3 / 16dp×3 / 32dp×2 —— 组内 / 行间 / 组间
    arr = blank()
    y = 60
    for gap in (32, 8, 8, 8, 16, 16, 16, 32, 32, 8, 8, 8):
        rect(arr, 20, y, 391, y + 28)
        y += 28 + gap
    d = M.measure(save(arr, "layered.png"), W, H)
    check("分层：孤立档 = 0", d["gap_body_singletons"], 0)
    check("分层：档数 ≥3（不是靠档数少通过）", d["gap_body_tiers"] >= 3, True)

    # ── 样本不足：空状态页只有 2~3 个间隙，「复用」不成立 ────────
    # 本包自己的 golden-empty.png 实测：全间隙 [32,19,4] → 旧实现判单例 2 → FAIL。
    # 少于 6 个间隙时返回 None，门禁走 optional（跳过 + 备注）。
    arr = blank()
    rect(arr, 20, 60, 391, 100)
    rect(arr, 150, 300, 260, 395)      # 居中图标
    rect(arr, 110, 430, 300, 452)      # 一句说明
    rect(arr, 120, 480, 290, 522)      # 一个按钮
    d = M.measure(save(arr, "short.png"), W, H)
    check("短屏：间隙样本 <6 → 不判定", d["gap_body_singletons"], None)
    check("短屏：样本数如实记录", d["gap_body_samples"] < 6, True)

    # ── 等距：1 档 ───────────────────────────────────────────────
    # 需要 ≥6 个 body 间隙（去首尾后），所以画 9 块
    arr = blank()
    y = 60
    for _ in range(9):
        rect(arr, 20, y, 391, y + 60)
        y += 60 + 12
    d = M.measure(save(arr, "uniform.png"), W, H)
    check("等距：孤立档 = 0", d["gap_body_singletons"], 0)

    # ── 末尾固定 CTA 前的留白不算「中间的大洞」 ───────────────────
    arr = blank()
    y = 60
    for _ in range(5):
        rect(arr, 20, y, 391, y + 44)
        y += 44 + 12
    # 末尾贴底的宽矮操作区，上方留 190dp 呼吸空间
    rect(arr, 20, H - 28 - 48, 391, H - 28)
    d = M.measure(save(arr, "tail_cta.png"), W, H)
    check("末尾 CTA 被识别", d["tail_cta_detected"], True)
    check("含 CTA 留白的离群比会误判", d["gap_outlier_ratio"] > 3.0, True)
    check("中段离群比放行", d["gap_outlier_ratio_body"] <= 3.0, True)

    # ── 真病灶：中间一个大洞（没有末尾 CTA 特征） ─────────────────
    arr = blank()
    y = 60
    for gap in (12, 12, 12, 190, 12, 12):
        rect(arr, 20, y, 391, y + 44)
        y += 44 + gap
    d = M.measure(save(arr, "real_hole.png"), W, H)
    check("真洞：中段离群比仍越界", d["gap_outlier_ratio_body"] > 3.0, True)

    # ── 通栏 Hero 必须参与焦点比较 ───────────────────────────────
    # 旧实现把所有通栏块当框架跳过，于是 214dp 高的头图被删出候选，
    # 剩下四张等重卡片算出焦点比 1.12 → 误判「没有主角」。
    #
    # 注：纯色块 Hero 要 260dp 才让焦点比过 3.0（实测 120/160/200/214/260dp
    # → 1.58/2.11/2.64/2.82/3.43）。真实界面的 Hero 带底色或图片，
    # 显著量远高于纯色块，所以这里用带色 Hero。
    #
    # 显著量 = 面积 × 与背景的色差。纯色块 Hero 要 260dp 才过 3.0
    # （实测 120/160/200/214/260dp → 1.58/2.11/2.64/2.82/3.43）。
    # 真实 Hero 里有标题文字和图标，显著量更高 —— 这里画上文字条。
    #
    # 这里只验证「Hero 进了候选」这个修复，不验证焦点比能过 3.0 ——
    # 纯色构造块上 Hero 面积只比卡片大 2.7 倍、色差小 1.85 倍，
    # 两者相抵后显著量仅 1.32 倍，**门禁判「没有主角」是对的**。
    # 真实界面的 Hero 带渐变/图片/大标题，显著量远高于纯色块
    # （typical-ai 实测 12.19）。
    arr = blank()
    rect(arr, 20, 56, 391, 270, (94, 106, 210))   # 214dp 高的通栏 Hero
    y = 300
    for _ in range(4):                            # 四张等重卡片
        rect(arr, 20, y, 371, y + 80)
        y += 80 + 12
    d = M.measure(save(arr, "hero.png"), W, H)
    check("通栏 Hero 参与焦点（旧实现会跳过它）", d["focus_blocks"], 5)
    check("Hero 计入后 Top1 是它", d["focus_top1_pct"] > d["focus_top2_pct"], True)

    # 真实形态：Hero 用深色（典型 AI 页的渐变头图）
    arr = blank()
    rect(arr, 20, 56, 391, 270, (60, 66, 140))
    rect(arr, 44, 96, 260, 128, (255, 255, 255))
    y = 300
    for _ in range(4):
        rect(arr, 20, y, 371, y + 80, (240, 240, 244))   # 浅灰卡片
        y += 80 + 12
    d = M.measure(save(arr, "hero_dark.png"), W, H)
    check("深色 Hero + 浅灰卡片 → 焦点比达标", d["focus_ratio"] >= 3.0, True)

    # ── 矮通栏（AppBar）仍然跳过 ─────────────────────────────────
    arr = blank()
    rect(arr, 0, 0, W, 64)               # 64dp 高的 AppBar
    rect(arr, 20, 120, 391, 300)
    rect(arr, 20, 320, 391, 340)
    d = M.measure(save(arr, "appbar.png"), W, H)
    check("AppBar 不参与焦点", d["focus_blocks"], 2)


def main() -> None:
    print("measure.py 自测 —— 构造图像 + 已知答案")
    case_focus()
    case_axis()
    case_gaps()
    case_void()
    case_contrast()
    case_hue()
    case_bugfix_regression()
    case_aa_fringe()
    case_layered_vs_scattered()
    case_params()

    print("\n" + "=" * 60)
    if FAILURES:
        print(f"FAIL: {len(FAILURES)} 项")
        for f in FAILURES:
            print(f"  - {f}")
        sys.exit(1)
    print("PASS: 全部通过")


if __name__ == "__main__":
    main()
