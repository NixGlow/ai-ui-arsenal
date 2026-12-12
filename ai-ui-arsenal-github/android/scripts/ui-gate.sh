#!/usr/bin/env bash
# ui-gate.sh —— 渲染结果的度量门禁
#
# 用途：把「这屏好看吗」变成一组可自动判定的数字。
# lint-ui.sh 查的是「写法合规吗」，本脚本查的是「画出来对不对」。
# 两者互补，不能互相替代。
#
# 用法：
#   ./ui-gate.sh                          # 扫 build/ui-shots/
#   ./ui-gate.sh path/to/shots           # 指定目录
#   ./ui-gate.sh --dp-width 411 --dp-height 915
#   ./ui-gate.sh --skip-gate             # 只报告不阻塞。证据会记 skip_gate=1，
#                                         # 之后不能在任何报告里写「门禁通过」
#   ./ui-gate.sh --strict-color          # 把「彩色占比 / 强调色面积」也当阻塞项
#   ./ui-gate.sh --profile list          # 屏型：list / detail / form / dashboard / empty
#   ./ui-gate.sh --verbose               # 连通过的指标一起打印（默认只报问题）
#   ./ui-gate.sh --help
#
# 焦点比自 v3.9.12 起只提示、不阻塞 —— 它是「显著量占比」，不是层级。
# 一屏「大卡片 + 主按钮」会被算成两块一样重，但它未必没有主角。
# 层级由 build/ui-thumbs 的缩略图三问判定（见 android-ui-visual §2.2）。
#
# 退出码：
#   0  全部通过
#   1  有指标越界（交付阻塞）
#   2  参数/环境错误

set -uo pipefail

# 留痕：跑完往 .ui-evidence/ 写一条，供 audit-claims.sh 核对"你声称跑过"是不是真的
# shellcheck source=_evidence.sh
source "$(dirname "$0")/_evidence.sh" 2>/dev/null || true

SHOTS=""
DP_WIDTH=411
DP_HEIGHT=915
SKIP_GATE=0
STRICT_COLOR=0
VERBOSE=0
PROFILE="auto"

while [ $# -gt 0 ]; do
  case "$1" in
    --dp-width) DP_WIDTH="${2:-411}"; shift 2 ;;
    --dp-width=*) DP_WIDTH="${1#*=}"; shift ;;
    --dp-height) DP_HEIGHT="${2:-915}"; shift 2 ;;
    --dp-height=*) DP_HEIGHT="${1#*=}"; shift ;;
    --skip-gate) SKIP_GATE=1; shift ;;
    --strict-color) STRICT_COLOR=1; shift ;;
    --profile) PROFILE="${2:-auto}"; shift 2 ;;
    --profile=*) PROFILE="${1#*=}"; shift ;;
    --verbose) VERBOSE=1; shift ;;
    -h|--help)
      sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) SHOTS="$1"; shift ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
[ -z "$SHOTS" ] && SHOTS="$PROJECT_ROOT/build/ui-shots"

MEASURE="$SCRIPT_DIR/measure.py"
if [ ! -f "$MEASURE" ]; then
  echo "ERROR: 找不到 measure.py（$MEASURE）" >&2
  exit 2
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: 需要 python3" >&2
  exit 2
fi

if ! python3 -c "import numpy, PIL" 2>/dev/null; then
  echo "ERROR: 缺少依赖，请运行：pip install numpy pillow" >&2
  exit 2
fi

if [ ! -e "$SHOTS" ]; then
  echo "ERROR: 找不到截图路径：$SHOTS" >&2
  echo "  先跑 ./ui-render.sh 生成 PNG" >&2
  exit 2
fi

TMP_JSON=""
WORK_DIR=""
cleanup() {
  [ -n "$TMP_JSON" ] && rm -f "$TMP_JSON"
  [ -n "$WORK_DIR" ] && rm -rf "$WORK_DIR"
  rm -f /tmp/ui-gate-measure.err
}
trap cleanup EXIT

# 单个 PNG 也接受 —— 直接度量那一张
if [ -f "$SHOTS" ]; then
  WORK_DIR="$(mktemp -d)"
  cp "$SHOTS" "$WORK_DIR"/
  SHOTS="$WORK_DIR"
fi

PNG_COUNT=$(find "$SHOTS" -name "*.png" -type f | wc -l | tr -d ' ')
if [ "$PNG_COUNT" -eq 0 ]; then
  echo "ERROR: $SHOTS 下没有 PNG" >&2
  exit 2
fi

# ---------------------------------------------------------------- 度量

TMP_JSON="$(mktemp)"

if ! python3 "$MEASURE" --json --dp-width "$DP_WIDTH" --dp-height "$DP_HEIGHT" \
      "$SHOTS" > "$TMP_JSON" 2>/tmp/ui-gate-measure.err; then
  echo "ERROR: measure.py 执行失败：" >&2
  cat /tmp/ui-gate-measure.err >&2
  exit 2
fi

# ---------------------------------------------------------------- 阈值判定

case "$PROFILE" in
  auto|list|detail|form|dashboard|empty) ;;
  *) echo "ERROR: --profile 只接受 auto|list|detail|form|dashboard|empty" >&2; exit 2 ;;
esac

python3 - "$TMP_JSON" "$SKIP_GATE" "$STRICT_COLOR" "$VERBOSE" "$PROFILE" <<'PYEOF'
import json
import sys

data = json.load(open(sys.argv[1]))
skip_gate = sys.argv[2] == "1"
strict_color = sys.argv[3] == "1"
verbose = sys.argv[4] == "1"
profile = sys.argv[5]

# 阈值来自 UI-REVIEW.md §3.4 —— 每一项都对应一个具体的视觉症状
#
# ── v3.9.5：空屏判据 ────────────────────────────────────────────────────
# 下面所有判据都是「越界才失败」。这带来一个致命的逻辑漏洞：
# **一个什么都没画的屏，没有任何指标会越界**，于是「全部通过」。
#
# 实测（v3.9.4 及以前）：
#   · 纯 #FAFAFA 空白 PNG        → 全部通过 ✅（焦点比 - / 间隙 0 档 / 轴线 0 档 / 色相 0 族）
#   · 只有 50×20 小方块的屏      → 全部通过 ✅（底部留白 49.8%，差 0.2 没触发）
#   · 整屏塞满碎块、无主次        → 全部通过 ✅（焦点比 None 被跳过）
#
# 三个「零样本」被当成了「零问题」：
#   1. focus_ratio = None      → 判据跳过（0 个块 = 没有主角，不是"不适用"）
#   2. gap_tiers = 0           → 满足 ≤3（没有任何间距 = 节奏最统一）
#   3. left_axis_tiers = 0     → 满足 ≤2（没有任何内容 = 对齐最好）
# 这就是"空集判真"。门禁要消灭的是「没内容、没主角」，
# 结果它给"彻底没内容"打了满分。
#
# 修法：先量「有没有东西」，再谈「东西好不好」。
EMPTY_SCREEN = {
    "min_area": 0.8,     # 内容像素占全屏面积的下限（%）
    "name": "内容面积",
    "symptom": "这一屏几乎没有画东西（空屏 / 渲染失败 / 白底白字）",
    "fix": "先确认 ui-render 真的把这一屏画出来了；"
           "空状态页也要有图标 + 一句说明 + 一个动作，不能是白板",
}

# ── v3.9.12：焦点比降为「提示」，并按屏型分档 ─────────────────────────
#
# 为什么不再阻塞：焦点比是「显著量占比」，不是视觉层级。
# 实测两屏（411×915，本包 §10 样本）：
#   够用版（状态卡 + 主按钮 + 设置行）  Top1 64.4% / Top2 23.9% → 2.7
#   堆料版（多一个日期条 + 统计入口）    Top1 54.7% / Top2 13.7% → 4.0
# 差 0.3 就判「没有主角」，但它明明有一个 44sp 的主数字。
# 阈值 3.0 是拍出来的，不是量出来的；拿它拦交付，只会逼人堆一个大色块。
#
# V4 分支的结论（2026-12，从 v3.3 分叉）比这更早：门禁只证明「没坏」，
# 层级交给 200px 缩略图三问。采纳一半 —— 焦点软判，但保留上限防「一块独大」。
# 屏型不同，阈值不同：列表页天然没有 hero，拿详情页的尺子量它必然误杀。
FOCUS_PROFILES = {
    "list":      dict(min=0.0, max=8.0,  label="列表 / 信息流"),
    "detail":    dict(min=1.6, max=12.0, label="详情 / 展示"),
    "form":      dict(min=0.0, max=8.0,  label="表单 / 设置"),
    "dashboard": dict(min=1.2, max=12.0, label="数据看板"),
    "empty":     dict(min=0.0, max=10.0, label="空状态 / 引导"),
}
FOCUS = FOCUS_PROFILES[profile if profile != "auto" else "list"]
FOCUS_LABEL = FOCUS["label"] + ("（auto 按列表处理）" if profile == "auto" else "")

# ── v3.9.12：多块、零文字的界面 = 线框/占位，不是成品 ────────────────
# 焦点比不再阻塞后，需要一条客观判据接住「四个等重灰块、一个字都没有」的屏。
# 单块零文字（启动图 / 纯插画）不算 —— 那是合法的，只拦「≥2 块 + 无字」。
NO_TEXT = {
    "name": "文字像素",
    "symptom": "≥2 个区块但整屏没有一个文字像素 —— 线框图 / 占位图，不是可交付的界面",
    "fix": "补上真实文案（标题 + 至少一处说明/数值）；"
           "如果这屏本来就是纯插画或启动图，用 --skip-gate 并在报告里写明理由",
}

THRESHOLDS = [
    {
        # ── v3.9.8：这条判据的方向被修正过 ──────────────────────────
        #
        # 旧判据是 `gap_effective_tiers ≤ 3`（档数越少越好）。
        # 它在奖励**均质**，而均质恰恰是 AI 产出的默认形态：
        #
        #   典型 AI 页（紫渐变 + emoji + 满屏 margin:12px 卡片堆）
        #     → 间隙 2 档 → 通过 ✅
        #   认真设计页（黑白 / 单焦点 / 组内 8 · 行间 13 · 组间 24 分层）
        #     → 间隙 4 档 → FAIL ❌「节奏不统一，看着散」
        #
        # 门禁给要消灭的东西（均质卡片堆）打了高分，
        # 把它要保护的东西（语义分层）判成病灶。
        #
        # 改成看**单例档**（去首尾边界留白后，只出现 1 次的档）：
        #   分层 → 每档都被反复使用，单例 0
        #   散   → 一堆只用一次的孤立值，单例 ≥2
        #
        # 五页对照实测（411×915）：
        #   bad-random  单例 5 → FAIL ✅   good-layered 单例 0 → PASS ✅
        #   bad-hole    离群 15.83 → FAIL ✅  good-two   单例 0 → PASS ✅
        #   good-uniform 单例 0 → PASS ✅
        #
        # 「档数」本身不再是判据 —— 4 档只要每档都复用，就是好的分层。
        "key": "gap_body_singletons",
        "max": 1,
        "name": "孤立间隙档数",
        "symptom": "间隙是随手写的：出现多个只用一次的间距值",
        "fix": "把间距收敛成「有语义的几档」（组内 / 行间 / 组间），"
               "每一档都要被反复使用；偶发的特殊值归到最近的一档。"
               "注意：档数多不是问题，孤立档才是",
        "cmp": "max",
        # 间隙样本 <6 时度量层返回 None。空状态页 / 短屏只有 2~3 个间隙，
        # 每档天然只出现一次 —— 这不是「随手写」，是**没有可复用的机会**。
        # 记 optional（跳过 + 备注），不能走 undef：undef 会让本包自己的
        # golden-empty.png（空状态靶子）被判「不能算通过」。
        "optional": True,
    },
    {
        "key": "left_axis_tiers",
        "max": 2,
        "name": "左缘轴线档数",
        "symptom": "没对齐，内容在漂",
        "fix": "所有内容左缘落到 screenH 的整数倍（卡片内 = screenH + cardPad）",
        "cmp": "max",
    },
    {
        # ── v3.9.8：改用 _body 版本，排除底部固定 CTA 前的留白 ────────
        #
        # 旧判据用 gap_outlier_ratio，它把「底部悬浮按钮上方的留白」
        # 当成了「中间空出一个大洞」。
        #
        # 实测（411×915）：
        #   认真设计页  末间隙 291dp / 中位 17dp → 离群比 17.1 → FAIL ❌
        #   剔除末尾 CTA 留白后 → 中段离群比 1.88 → PASS ✅
        #   真病灶页（Lattice 式中间大洞）→ 15.83，仍然 FAIL ✅
        #
        # 度量层判定「末尾固定操作区」要三条同时成立：
        #   a. 大间隙是最后一个   b. 它下面那块贴底（<8% 屏高）
        #   c. 那块是操作区形态（宽 >60% 屏宽、矮 <80dp）
        "key": "gap_outlier_ratio_body",
        "max": 3.0,
        "name": "中段间隙离群比",
        "symptom": "中间空出一个大洞（Lattice 实测 104.5dp）",
        "fix": "找出那个孤立的间距，统一到 sectionGap；"
               "常见成因是 fillParentMaxHeight / 固定 height 硬撑。"
               "注意：底部固定按钮上方的留白不算洞，已自动排除",
        "cmp": "max",
    },
    {
        "key": "hue_families",
        "max": 3,
        "name": "色相族数",
        "symptom": "彩虹页",
        "fix": "强调色压到 ≤10% 面积，其余交给中性色阶",
        "cmp": "max",
    },
    {
        "key": "text_contrast_ratio",
        "min": 4.5,
        "name": "文字对比度",
        "symptom": "正文读不清",
        "fix": "正文用 onSurface，次要用 onSurfaceVariant，别用自定义灰",
        "cmp": "min",
        "optional": True,   # 没采到文字像素时跳过
    },
    {
        # ── v3.2 新增：这两条以前只是"参考打印"，没有进入判定 ──────
        # 「画面 85% 以上是低饱和中性色」和「强调色面积 ≤ 10%」
        # 是参考图准入的两条硬条件，一直写在 SAMPLES.md 里，
        # 但因为 measure.py 的归并逻辑把强调色像素吃掉了
        # （accent_area_pct 恒等于 0），所以根本没法判。
        # 度量层修好后，这里把它们接进判定。
        #
        # 实测基线（本 kit 自己的靶子 + 开源项目 + ACSIDE 实拍）：
        #   golden-filled 0.3% / golden-empty 1.5%
        #   ACSIDE 三张实拍 0.7% ~ 1.1%
        #   komi 2.4% ~ 4.3%
        #   ObtainX 22.2% ~ 41.3%  ← 整屏橄榄黄铺底，超标
        "key": "chromatic_area_pct",
        "max": 15.0,
        "name": "画面彩色占比",
        "symptom": "整屏都在喊，不是「中性打底、强调点缀」",
        "fix": "把大面积彩色收掉：彩色留给按钮/选中/焦点，"
               "其余回到 surfaceContainer 中性阶",
        "cmp": "max",
        # v3.2：默认**只警告不阻塞**。
        # 这两条会改变所有老项目的判定结果（度量口径在 v3.2 修过），
        # 直接阻塞会让存量项目一夜之间交付不了。
        # 想立刻收严就跑 --strict-color；后续版本会默认开启。
        "level": "block" if strict_color else "warn",
    },
    {
        "key": "accent_area_pct",
        "max": 10.0,
        "name": "强调色面积",
        "symptom": "强调色铺得太开，界面没有主角",
        "fix": "强调色只出现在主按钮、选中态、焦点三处；"
               "大面积区域改用 surfaceContainer 层级",
        "cmp": "max",
        "level": "block" if strict_color else "warn",
    },
]

# 留白指标：下半屏大面积空白。
#
# 依据是 Lattice 实测：坏屏底部空白 56.9% / 69.5%，好屏 45% 上下。
#
# ── v3.1 修复：单看底部留白会误伤短列表 ───────────────────────────────
# 底部留白 54% 有两种完全不同的成因：
#   (a) 短滚动列表：内容本来就填不满屏，底部留白大但版面正常
#   (b) 重心浮空：内容被硬挪到中段（如 fillParentMaxHeight(0.72f)），下半屏全空
# v3.0 只看底部留白 → (a) 也会被判失败，逼用户每次用 --skip-gate 逃生，
# 门禁就名存实亡了。
#
# 现在用**复合条件**分开这两者：
#   底部留白 > 50%  且  内容实际占屏高 < 35%  →  阻塞
# 也就是"既空、内容又少得可怜"才算病灶。
#
# 为什么不用"上下留白对称度"？因为 AppBar 本身算内容，
# 顶部留白恒为 0，永远测不出"居中"还是"偏上"，这个信号不成立。
# 为什么不用"内容重心"？短列表重心天然偏上，会误伤。
BOTTOM_VOID = {
    "max": 50.0,                 # 底部留白上限
    "min_content_height": 35.0,  # 内容占屏高下限（低于此值才判病灶）
    "min_top_void": 8.0,         # 顶部留白下限（上方也有空白 = 内容被推下去了）
    "name": "底部留白",
    "symptom": "下半屏大面积空白，页面重心浮在上面",
    "fix": "空状态用 Box(Center) 居中 + heightIn(min=…)；"
           "别用 fillParentMaxHeight(0.72f) 把内容硬往下挪；"
           "或补充内容让这一屏填满",
}

blocked = []
undecided = []
notes = []
warn_count = 0      # 只提示，不阻塞（v3.2 新增的"建议级"）

print(f"屏型：{FOCUS_LABEL}")
print()

for d in data:
    fname = d["file"]
    warns = []      # 每屏独立：否则上一屏的建议会串到下一屏的标题下
    print(f"── {fname}  ({d['size'][0]}x{d['size'][1]})")
    bv = d.get("bottom_void_pct")
    tv = d.get("top_void_pct")
    asym = d.get("void_asymmetry")
    cen = d.get("content_centroid_pct")
    tc = d.get("text_contrast_ratio")
    # v3.2：概览压成 3 行（原来是 9 行）。要看全量明细用 --verbose。
    if verbose:
        print(f"   焦点        块数 {d['focus_blocks']}  "
              f"Top1 {d.get('focus_top1_pct',0)}%  Top2 {d.get('focus_top2_pct',0)}%  "
              f"比值 {d.get('focus_ratio','-')}")
        print(f"   纵向节奏    间隙档数 {d['gap_effective_tiers']}  实测 {d['gap_values_dp']}")
        print(f"   左缘轴线    {d['left_axis_tiers']} 档  {d['left_edges_px']}")
        print(f"   底部空白    {bv}%   顶部留白 {tv}%   "
              f"内容高度 {d.get('content_height_pct','-')}% 屏高")
        print(f"   内容重心    {cen if cen is not None else '-'}%  (屏幕中点 50%)  "
              f"上下不对称 {asym if asym is not None else '-'}%")
        print(f"   色相预算    {d['hue_families']} 族  "
              f"(强调色 {d.get('accent_area_pct', 0)}% @ {d.get('accent_hue')}°)")
        print(f"   画面彩色    {d.get('chromatic_area_pct', 0)}%  (要求 ≤ 15%)")
        print(f"   文字对比度  {tc if tc else '未能判定'}:1")
    else:
        print(f"   焦点比 {d.get('focus_ratio','-')}  间隙 {d['gap_effective_tiers']}档  "
              f"轴线 {d['left_axis_tiers']}档  色相 {d['hue_families']}族  "
              f"对比度 {tc if tc else '-'}:1")
        print(f"   底部空白 {bv}%  顶部 {tv}%  内容高度 {d.get('content_height_pct','-')}%  "
              f"重心 {cen if cen is not None else '-'}%  "
              f"彩色 {d.get('chromatic_area_pct', 0)}%  "
              f"强调 {d.get('accent_area_pct', 0)}%")

    fails = []
    undef = []          # 判据没有产出样本 —— 既不是通过，也不是失败

    # ── 第 0 关：这一屏到底有没有画东西 ──────────────────────────────
    area = d.get("content_area_pct")
    empty = False
    if area is None:
        # 老版 measure.py 没有这个字段。不能当作"内容充足"，
        # 也不能当作"空屏" —— 记成无法判定，走 undef 通道。
        undef.append((EMPTY_SCREEN, "metric_missing"))
    elif area < EMPTY_SCREEN["min_area"]:
        empty = True
        print(f"   [FAIL] {EMPTY_SCREEN['name']:<16} {area}%  "
              f"(要求 ≥ {EMPTY_SCREEN['min_area']}%)")
        fails.append((EMPTY_SCREEN, area))

    # v3.9.12：多块 + 零文字 = 线框/占位
    tp = d.get("text_pixels")
    fb = d.get("focus_blocks") or 0
    if tp is not None and tp == 0 and fb >= 2:
        print(f"   [FAIL] {NO_TEXT['name']:<16} 0  (要求 ≥2 块的界面至少要有文字)")
        fails.append((NO_TEXT, 0))

    for t in THRESHOLDS:
        v = d.get(t["key"])
        if v is None:
            if t.get("optional"):
                notes.append(f"{fname}: {t['name']} 未能判定（跳过）")
            elif t.get("allow_no_sample"):
                notes.append(f"{fname}: {t['name']} 无样本（等重列表属正常，未纳入判定）")
            else:
                # 关键：以前的写法是 continue，等于「没有样本 = 通过」。
                # 密集列表可能真的没有可分辨的内容块，那说明"主次"这件事
                # 根本没被验证过，不能盖章说通过。
                undef.append((t, "no_sample"))
            continue
        if t["cmp"] == "min":
            ok = v >= t["min"]
            limit = f"≥ {t['min']}"
        else:
            ok = v <= t["max"]
            limit = f"≤ {t['max']}"
        if ok:
            status = "ok"
        elif t.get("level") == "warn":
            status = "提示"
        else:
            status = "FAIL"
        # v3.2：通过项默认不打印（AI 每轮都要读这份报告，
        # 全打一遍纯属浪费上下文）。要看全量用 --verbose。
        if ok and not verbose:
            pass
        else:
            print(f"   [{status}] {t['name']:<16} {v}  (要求 {limit})")
        if not ok:
            if t.get("level") == "warn":
                warns.append((t, v))
            else:
                fails.append((t, v))

    # v3.9.12：焦点软判（不阻塞，但要回应）
    fr = d.get("focus_ratio")
    if fr is not None:
        if fr < FOCUS["min"]:
            print(f"   [建议] {'焦点偏弱':<16} {fr}  (参考 ≥ {FOCUS['min']}，{FOCUS_LABEL})")
            warns.append(({"name": "焦点偏弱",
                           "symptom": "该有主角却没占住（显著量占比偏低）",
                           "fix": "把主数字/主文案拉大一档，其余压成 inline；"
                                  "或改用 --profile list 声明这是一张列表"},
                          fr))
        elif fr > FOCUS["max"]:
            print(f"   [建议] {'焦点独大':<16} {fr}  (参考 ≤ {FOCUS['max']}，{FOCUS_LABEL})")
            warns.append(({"name": "焦点独大",
                           "symptom": "一块吃掉整屏，其余内容没有位置",
                           "fix": "把这块拆成 Hero + 次级信息；留白不是层级"},
                          fr))
    else:
        notes.append(f"{fname}: 焦点比 无样本（块不足 2 个，按屏型人工判断）")

    if bv is not None:
        ch = d.get("content_height_pct")
        tv2 = d.get("top_void_pct")
        # 复合条件（三个都要满足才算病灶）：
        #   底部空   > 50%      —— 下半屏有大片空白
        #   内容少   < 35% 屏高 —— 内容本身也稀疏
        #   顶部也空 > 8%       —— 内容不是从顶部开始的（被推到了中间）
        #
        # 最后一条是关键：**短滚动列表内容从顶部开始、上方没空**，
        # 只有"内容被硬挪到中段"才上下都空。只看底部留白分不开这两种。
        too_empty = bv > BOTTOM_VOID["max"]
        too_sparse = ch is None or ch < BOTTOM_VOID["min_content_height"]
        pushed_down = tv2 is not None and tv2 > BOTTOM_VOID["min_top_void"]
        if too_empty and too_sparse and pushed_down:
            # 注意方向：顶部留白 **> 8%** 才是"内容被推下去"，不是 ≤。
            # v3.6 及更早这里打印成"顶部留白 ≤ 8%"，与判定条件正好相反，
            # 照着报告改会越改越错（把内容往上挪反而不满足病灶条件）。
            print(f"   [FAIL] {BOTTOM_VOID['name']:<16} {bv}%  "
                  f"(要求 底部留白 ≤ {BOTTOM_VOID['max']}% 且内容高度 ≥ "
                  f"{BOTTOM_VOID['min_content_height']}% 且顶部留白 > "
                  f"{BOTTOM_VOID['min_top_void']}%；实测 底部{bv}% 内容{ch}% 顶部{tv2}%)")
            fails.append((BOTTOM_VOID, bv))
        elif too_empty and not empty:
            # v3.9.5：空屏不适用这条豁免。
            # 以前 blank.png 的 bv=100%、tv=0% 会走进这里，打印
            # 「内容从顶部开始，是短列表，不阻塞」——把一张白板解释成短列表。
            reason = "内容从顶部开始，是短列表" if not pushed_down else "内容高度充足"
            print(f"   [提示] {BOTTOM_VOID['name']:<16} {bv}%  "
                  f"（{reason}，不阻塞）")
        elif verbose:
            print(f"   [ok] {BOTTOM_VOID['name']:<16} {bv}%  "
                  f"(要求 ≤ {BOTTOM_VOID['max']}%)")

    if fails:
        print("   ── 需要修：")
        for t, v in fails:
            print(f"      · {t['name']} = {v} → {t['symptom']}")
            print(f"        修法：{t['fix']}")
        blocked.append(fname)
    elif undef:
        # 有内容、但关键判据没产出样本（例如整屏一坨、分不出内容块）。
        # 这不是失败，但**更不能算通过** —— 它从来没被验证过。
        print("   ── 无法判定（这几项没有产出样本，不能算通过）：")
        for t, _why in undef:
            print(f"      · {t['name']}：{t['symptom']}")
        undecided.append(fname)
    if warns:
        print("   ── 建议（不阻塞交付）：")
        for t, v in warns:
            print(f"      · {t['name']} = {v} → {t['symptom']}")
            print(f"        修法：{t['fix']}")
        warn_count += len(warns)
    print()

print("=" * 66)
if notes:
    print("备注：")
    for n in notes:
        print(f"  · {n}")
    print()

if not blocked and not undecided:
    if warn_count:
        print(f"结论：全部通过 ✅（另有 {warn_count} 条建议，不阻塞交付）")
    else:
        print("结论：全部通过 ✅")
    sys.exit(0)

if not blocked and undecided:
    # v3.9.5：没有样本 ≠ 通过。
    # 以前的套路是「焦点比 - ，其余全绿 → 全部通过」，于是整屏塞满碎块、
    # 分不出任何内容块的页面反而是满分。
    print(f"结论：不能算通过 —— {len(undecided)} 张有判据没有产出样本 ⚠️")
    for f in undecided:
        print(f"  · {f}")
    print()
    print("「测不到」和「合格」是两件事。改到能测出主次，或人工看图后写进报告。")
    if skip_gate:
        print("(--skip-gate 已启用，不阻塞交付，但这些项确实没被验证)")
        sys.exit(0)
    sys.exit(1)

print(f"结论：{len(blocked)} 张未达标 ❌")
for f in blocked:
    print(f"  · {f}")
if undecided:
    print(f"      另 {len(undecided)} 张有判据无法判定：{'、'.join(undecided)}")
print()
if skip_gate:
    print("(--skip-gate 已启用，不阻塞交付，但这些问题是真的)")
    sys.exit(0)
print("交付阻塞：先按上面的修法改，再重跑 ui-render.sh + ui-gate.sh。")
print()
print("提醒：门禁只管可量化的症状。")
print("     过了门禁不等于好看 —— 还要【Read 那张 PNG】自己看一眼。")
sys.exit(1)
PYEOF

_gate_code=$?
evidence_record "ui-gate" "$_gate_code" \
  "png=$PNG_COUNT" "dp=${DP_WIDTH}x${DP_HEIGHT}" "skip_gate=$SKIP_GATE" "profile=$PROFILE" "ran=true"
exit "$_gate_code"
