#!/usr/bin/env python3
"""token-audit.py —— 技能包的读取成本体检。

为什么需要它：
  技能包最容易在“补文档”时膨胀。单篇看着不长，一次任务读 5 篇就 1 万多 token。
  这个脚本只做两件事：
    1. 按文件类型给出预算，超了直接失败（--check）；
    2. 算三种典型任务的读取量，超过 12k 就提示先收窄范围。

估算口径：CJK 按 1 字 ≈ 1 token，其余字符按 4 字符 ≈ 1 token。
不是精确 tokenizer，但足够发现“这篇明显太胖”。

── v3.7 修复（真 bug）──────────────────────────────────────────────
v3.6 的预算判定写成 `for ... in rows[:args.top]`：只检查排序后的**前 12 个**文件。
第 13 个起，无论多大都不会 FAIL —— 自检里的“无硬预算超限”是假的。
现在：预算判定遍历全部文件；`--top` 只控制表格打印多少行。
另加 `--root`，让自检能用一个 13 文件的夹具把这条钉死。
"""
from __future__ import annotations

import argparse
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

SKILL_SOFT = 4200
SKILL_HARD = 5500
# 命令是「一次调用走完整个流程」，v3.8 从 8 步扩到 11 步（三张表 + 真机），
# 软预算从 2400 调到 2800；硬预算不变——再胖就该拆文件了。
COMMAND_SOFT = 2800
COMMAND_HARD = 3200
REF_SOFT = 3200
REF_HARD = 7000
GOLDEN_SOFT = 6500
GOLDEN_HARD = 7500

# 典型任务的“按需读取”上限。超过就该先停下来问，而不是继续整份吞。
TASK_CAP = 12_000

PLANS = {
    "MD3 一屏": [
        "android/skills/compose-ui/SKILL.md",
        "android/skills/md3-ui/SKILL.md",
        "android/skills/md3-ui/references/golden-screen.kt",
        "android/skills/md3-ui/references/layout-recipes.md",
    ],
    "M3E 一屏": [
        "android/skills/compose-ui/SKILL.md",
        "android/skills/m3e-ui/SKILL.md",
        "android/skills/m3e-ui/references/golden-screen.kt",
        "android/skills/m3e-ui/references/anti-slop.md",
    ],
    "Miuix 一屏": [
        "android/skills/compose-ui/SKILL.md",
        "android/skills/miuix-ui/SKILL.md",
        "android/skills/miuix-ui/references/golden-screen.kt",
        "android/skills/miuix-ui/references/miuix-mapping.md",
    ],
}

# 黄金样板按行号读，不按全文算。这个值接近“读 50~90 行”的量。
GOLDEN_INDEXED_TOKENS = 1200


def estimate(text: str) -> int:
    cjk = len(re.findall(r"[\u4e00-\u9fff]", text))
    other = len(text) - cjk
    return cjk + math.ceil(other / 4)


def display_width(s: str) -> int:
    """终端显示宽度（CJK 占 2 列），用于对齐表格。"""
    return sum(2 if ord(ch) > 0x2E80 else 1 for ch in s)


def pad(s: str, width: int) -> str:
    return s + " " * max(0, width - display_width(s))


def classify(path: Path) -> tuple[str, int, int]:
    name = path.name
    rel = path.relative_to(ROOT).as_posix()
    if name == "SKILL.md":
        return "SKILL", SKILL_SOFT, SKILL_HARD
    if "golden-screen" in name:
        return "golden", GOLDEN_SOFT, GOLDEN_HARD
    if rel.startswith("android/commands/"):
        return "command", COMMAND_SOFT, COMMAND_HARD
    if rel.startswith("android/designsystem/"):
        # 主题/人格源码是给“查字段”用的，不鼓励整份读；按代码预算，不按文档预算。
        if path.suffix.lower() == ".kt":
            return "design-code", 7000, 8000
        return "design", 2200, 2800
    return "reference", REF_SOFT, REF_HARD


def targets() -> list[Path]:
    out: list[Path] = []
    for base in (
        ROOT / "android" / "skills",
        ROOT / "android" / "commands",
        ROOT / "android" / "designsystem",
        ROOT / "core" / "skills",
    ):
        if not base.exists():
            continue
        out.extend(
            p
            for p in base.rglob("*")
            if p.suffix.lower() in {".md", ".kt"}
            and not any(x in p.parts for x in {"build", ".gradle", "__pycache__", "templates"})
        )
    return sorted(set(out))


def main() -> int:
    global ROOT
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="超硬预算时退出 1")
    ap.add_argument("--top", type=int, default=12, help="只控制打印前 N 行，不影响预算判定")
    ap.add_argument("--root", default=str(ROOT), help="被检查的包根目录（自检夹具用）")
    args = ap.parse_args()
    ROOT = Path(args.root).resolve()

    if not ROOT.exists():
        print(f"ERROR: 找不到包根目录：{ROOT}", file=sys.stderr)
        return 2

    rows = []
    for p in targets():
        text = p.read_text(encoding="utf-8", errors="ignore")
        kind, soft, hard = classify(p)
        rows.append({
            "tokens": estimate(text),
            "chars": len(text),
            "path": p,
            "rel": p.relative_to(ROOT).as_posix(),
            "kind": kind,
            "soft": soft,
            "hard": hard,
        })
    rows.sort(reverse=True, key=lambda r: r["tokens"])

    print(f"扫描 {len(rows)} 个文件，估算总量 {sum(r['tokens'] for r in rows):,} tokens")
    print()
    print(f"{'tokens':>7}  {'chars':>7}  {'预算':>12}  文件")
    print("-" * 78)

    # 预算判定：**全部文件**，不是只看表格里的前 N 个。
    failures = []
    warnings = []
    for r in rows:
        r["status"] = "ok"
        if r["tokens"] > r["hard"]:
            r["status"] = f"FAIL >{r['hard']}"
            failures.append(r)
        elif r["tokens"] > r["soft"]:
            r["status"] = f"WARN >{r['soft']}"
            warnings.append(r)

    for r in rows[: max(0, args.top)]:
        print(f"{r['tokens']:7,}  {r['chars']:7,}  {r['status']:>12}  {r['rel']}")

    # 超预算但没进表格的，也必须点名——否则“看不见”就等于“没问题”。
    shown = {r["rel"] for r in rows[: max(0, args.top)]}
    hidden = [r for r in failures + warnings if r["rel"] not in shown]
    if hidden:
        print()
        print("预算超限（未进上表，但已计入判定）：")
        for r in sorted(hidden, key=lambda x: -x["tokens"]):
            print(f"  {r['status']:<12} {r['tokens']:>7,}  {r['rel']}")

    print()
    print(f"{'任务':<12} {'估算读取':>9}  {'上限':>6}")
    print("-" * 42)
    plan_fail = []
    for name, files in PLANS.items():
        total = 0
        for rel in files:
            p = ROOT / rel
            if not p.exists():
                continue
            n = GOLDEN_INDEXED_TOKENS if "golden-screen" in p.name else estimate(
                p.read_text(encoding="utf-8", errors="ignore")
            )
            total += n
        flag = "ok" if total <= TASK_CAP else "OVER"
        print(f"{pad(name, 12)} {total:>9,}  {TASK_CAP:>6,}  {flag}")
        if total > TASK_CAP:
            plan_fail.append((name, total))

    print()
    print(f"说明：单个任务建议 ≤ {TASK_CAP:,} tokens；黄金样板按行号读，按 "
          f"{GOLDEN_INDEXED_TOKENS:,} 估算，不按全文。")

    if warnings:
        print(f"WARN: {len(warnings)} 篇超过软预算（不阻塞，但下次别再往上加）")
    if failures:
        print(f"FAIL: {len(failures)} 篇超过硬预算")
    if args.check and (failures or plan_fail):
        for r in failures:
            print(f"FAIL: {r['rel']} = {r['tokens']:,} tokens > 硬预算 {r['hard']:,}")
        for name, total in plan_fail:
            print(f"FAIL: {name} 读取量 {total:,} > {TASK_CAP:,}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
