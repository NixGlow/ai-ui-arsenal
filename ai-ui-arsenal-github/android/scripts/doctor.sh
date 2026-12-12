#!/usr/bin/env bash
# doctor.sh —— 安装体检：回答"我装了，但 AI 到底会不会用"
#
# 解决的问题：
# "技能包装了、规则也写了，AI 还是照自己的来" —— 八成不是 AI 抗命，是它根本没加载到。
# 宿主只认特定目录 + 特定 frontmatter；装错位置等于没装，且不会有任何报错。
#
# 用法：
#   bash scripts/doctor.sh                    # 体检当前项目 + 本机所有宿主
#   bash scripts/doctor.sh --project /path/to/app
#   bash scripts/doctor.sh --home /tmp/fakehome   # 模拟一个没装过的环境
#
# 检查四组：
#   1. 宿主：skills 目录在哪、里面有没有本包的技能
#   2. 技能：frontmatter 合法吗（name / description / 与目录名一致）
#   3. 命令：/ui-screen、/android-ui-check 有没有落到宿主认的位置
#   4. 项目：CLAUDE.md / DESIGN.md / scripts / .ui-evidence
#
# 退出码：0 = 至少一个宿主能加载且项目侧齐全；1 = 存在"装了但不会被加载"；2 = 参数错误

set -uo pipefail

PROJECT="$PWD"
FAKE_HOME=""
QUIET=0

while [ $# -gt 0 ]; do
  case "$1" in
    --project) PROJECT="${2:-$PWD}"; shift 2 ;;
    --project=*) PROJECT="${1#*=}"; shift ;;
    --home) FAKE_HOME="${2:-}"; shift 2 ;;
    --home=*) FAKE_HOME="${1#*=}"; shift ;;
    --quiet) QUIET=1; shift ;;
    -h|--help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

command -v python3 >/dev/null 2>&1 || { echo "需要 python3" >&2; exit 2; }
[ -d "$PROJECT" ] || { echo "ERROR: 项目目录不存在：$PROJECT" >&2; exit 2; }

PROJECT_DIR="$PROJECT" DOCTOR_HOME="${FAKE_HOME:-$HOME}" DOCTOR_QUIET="$QUIET" \
python3 - <<'PY'
import os, pathlib, re, sys

proj = pathlib.Path(os.environ["PROJECT_DIR"]).resolve()
home = pathlib.Path(os.environ["DOCTOR_HOME"]).expanduser().resolve()
quiet = os.environ.get("DOCTOR_QUIET") == "1"

# 本包期望被加载的技能（装了哪个是哪个，不要求全有）
EXPECT_SKILLS = [
    "android-design-direction", "android-ui-visual", "compose-ui",
    "m3e-ui", "md3-ui", "miuix-ui",
    "product-ia", "ui-patterns", "runtime-verify",
    "ctx-frugal", "brief-output",
]
EXPECT_CMDS = ["ui-screen.md", "android-ui-check.md"]

HOSTS = [
    ("Claude Code（全局）", home / ".claude" / "skills", home / ".claude" / "commands"),
    ("Claude Code（项目）", proj / ".claude" / "skills", proj / ".claude" / "commands"),
    ("MCode / 工作区", proj / ".skills", proj / "commands"),
    ("Android Studio Agent", proj / ".agent" / "skills", None),
    ("Cursor", home / ".cursor" / "skills", None),
    ("Codex CLI", home / ".codex" / "skills", None),
]

ok = warn = bad = 0
MARK = {"ok": "[ OK ]", "warn": "[ !! ]", "bad": "[FAIL]"}

def say(mark, text):
    global ok, warn, bad
    if mark == "ok":
        ok += 1
    elif mark == "warn":
        warn += 1
    else:
        bad += 1
    if quiet and mark == "ok":
        return
    print(f"{MARK[mark]} {text}")

def parse_frontmatter(p: pathlib.Path):
    try:
        s = p.read_text(encoding="utf-8", errors="ignore")
    except Exception:
        return None, s if "s" in dir() else ""
    if not s.startswith("---"):
        return None, s
    end = s.find("\n---", 3)
    if end < 0:
        return None, s
    block = s[3:end]
    meta = {}
    for line in block.splitlines():
        m = re.match(r"^([A-Za-z_][\w-]*)\s*:\s*(.*)$", line)
        if m:
            meta[m.group(1)] = m.group(2).strip().strip('"').strip("'")
    return meta, s

print()
print("════════════════════════════════════════════════════════")
print("安装体检（doctor）")
print("════════════════════════════════════════════════════════")
print(f"项目：{proj}")
print(f"HOME：{home}")
print()

# ---------- 1. 宿主 ----------
loaded_hosts = []
print("── 1. 宿主：装了没有，装的位置对不对 ──")
for name, sk_dir, cmd_dir in HOSTS:
    if not sk_dir.exists():
        if sk_dir.is_symlink() and not sk_dir.exists():
            say("bad", f"{name}：{sk_dir} 是悬空软链（目标不存在）→ 删掉重建")
        continue
    if sk_dir.is_symlink() and not sk_dir.exists():
        say("bad", f"{name}：{sk_dir} 是悬空软链 → 删掉重建")
        continue
    found = []
    try:
        for child in sk_dir.iterdir():
            if child.is_dir() and (child / "SKILL.md").exists():
                found.append(child.name)
    except PermissionError:
        say("bad", f"{name}：{sk_dir} 读不了（权限）")
        continue
    hits = [s for s in EXPECT_SKILLS if s in found]
    if not hits:
        say("warn", f"{name}：{sk_dir} 存在，但里面没有本包的技能（{len(found)} 个其他技能）")
        continue
    missing = [s for s in EXPECT_SKILLS if s not in found and s not in
               ("ctx-frugal", "brief-output")]
    if len(hits) < 5:
        say("warn", f"{name}：只装了 {len(hits)}/{len(EXPECT_SKILLS)} 个（{', '.join(hits)}）"
                    f" → 建议重跑 install.sh --force")
    else:
        say("ok", f"{name}：{sk_dir} 有 {len(hits)} 个技能，能加载")
    loaded_hosts.append((name, sk_dir, found, cmd_dir))

if not loaded_hosts:
    say("bad", "没有找到任何一个已装技能包的宿主目录 → 装的位置不对，AI 完全看不到这套规则")

# ---------- 2. 技能合法性 ----------
print()
print("── 2. 技能：frontmatter 合不合法（不合法的会被静默跳过）──")
checked = 0
seen_dirs = set()
done_skills = set()
for host_name, sk_dir, found, _ in loaded_hosts:
    real = str(sk_dir.resolve())
    if real in seen_dirs:
        continue
    seen_dirs.add(real)
    for s in found:
        if s not in EXPECT_SKILLS or s in done_skills:
            continue
        done_skills.add(s)
        p = sk_dir / s / "SKILL.md"
        meta, text = parse_frontmatter(p)
        checked += 1
        if meta is None:
            say("bad", f"{s}/SKILL.md 没有 frontmatter（以 --- 开头）→ 宿主不会加载")
            continue
        name = meta.get("name", "")
        desc = meta.get("description", "")
        problems = []
        if not name:
            problems.append("缺 name")
        elif name != s:
            problems.append(f"name({name}) 与目录名({s}) 不一致")
        if not desc:
            problems.append("缺 description")
        elif len(desc) < 40:
            problems.append(f"description 只有 {len(desc)} 字，触发概率很低")
        if len(text) > 24000:
            problems.append(f"文件 {len(text)//1000}k 字，加载后容易挤掉别的上下文")
        if problems:
            say("bad", f"{s}：" + "；".join(problems))
        else:
            say("ok", f"{s}：frontmatter 合法（desc {len(desc)} 字）")

if checked == 0:
    say("warn", "没有可检查的技能（先解决第 1 组）")

# ---------- 3. 命令 ----------
print()
print("── 3. 命令：/ui-screen 这些到底存不存在 ──")
cmd_found = 0
for host_name, sk_dir, found, cmd_dir in loaded_hosts:
    if not cmd_dir:
        continue
    if not cmd_dir.exists():
        say("warn", f"{host_name}：命令目录 {cmd_dir} 不存在 → /ui-screen 不可用")
        continue
    hits = [c for c in EXPECT_CMDS if (cmd_dir / c).exists()]
    if hits:
        cmd_found += len(hits)
        say("ok", f"{host_name}：{cmd_dir} 有 {', '.join(hits)}")
    else:
        say("warn", f"{host_name}：{cmd_dir} 里没有 ui-screen.md / android-ui-check.md")
if cmd_found == 0:
    say("warn", "一个命令都没装 → 只能靠 SKILL.md 自动触发，主动流程走不起来")

# ---------- 4. 项目侧 ----------
print()
print("── 4. 项目：规则有没有落到这个工程里 ──")
claude = proj / "CLAUDE.md"
if claude.exists():
    txt = claude.read_text(encoding="utf-8", errors="ignore")
    need = {
        "功能清单/入口表": "入口表",
        "点击语义": "点击语义",
        "读取顺序": "读取顺序",
        "交付纪律": "没有证据",
    }
    miss = [k for k, v in need.items() if v not in txt]
    if miss:
        say("warn", f"项目根 CLAUDE.md 缺：{', '.join(miss)} → 旧版模板，重跑 install.sh --force")
    else:
        say("ok", "项目根 CLAUDE.md 含三张表 + 读取顺序 + 交付纪律")
else:
    say("bad", "项目根没有 CLAUDE.md → 这个工程的 AI 完全不知道有这套规则")

if (proj / "DESIGN.md").exists():
    say("ok", "DESIGN.md 存在（视觉靶子）")
else:
    say("warn", "没有 DESIGN.md → 视觉方向只能靠模型自由发挥")

scripts = proj / "scripts"
need_scripts = ["lint-ia.sh", "ia_check.py", "lint-ui.sh", "style-check.sh",
                   "style_check.py", "ui-gate.sh", "smoke.sh",
                   "audit-claims.sh", "_evidence.sh", "gate-all.sh", "build-check.sh"]
if scripts.is_dir():
    miss = [s for s in need_scripts if not (scripts / s).exists()]
    noexec = [s for s in need_scripts if (scripts / s).exists() and not os.access(scripts / s, os.X_OK)]
    if miss:
        say("warn", f"scripts/ 缺 {', '.join(miss)} → 对应门禁跑不了")
    elif noexec:
        say("warn", f"scripts/ 这些没有执行位：{', '.join(noexec)} → chmod +x scripts/*.sh")
    else:
        say("ok", "scripts/ 齐全且可执行")
else:
    say("bad", "项目里没有 scripts/ → 门禁一个都跑不了，全靠模型自觉")

evi = proj / ".ui-evidence"
if evi.is_dir() and list(evi.glob("*.json")):
    n = len(list(evi.glob("*.json")))
    say("ok", f".ui-evidence/ 有 {n} 条运行记录（说明门禁真的跑过）")
else:
    say("warn", ".ui-evidence/ 还是空的 → 门禁从没跑过，或者跑了没留痕（旧版脚本）")

# ---------- 汇总 ----------
print()
print("────────────────────────────────────────────────────────")
print(f"通过 {ok}   提醒 {warn}   阻塞 {bad}")
print()
if not loaded_hosts:
    print("结论：这套包现在对你的 AI 是隐形的。")
    print("修法：在项目里重跑 install.sh --project --track android --style <你的风格层>，")
    print("      然后重跑本脚本，看到『能加载』为止。")
    sys.exit(1)
if bad:
    print("结论：有硬伤，AI 会静默跳过一部分规则。先修上面标 [bad] 的项。")
    sys.exit(1)
if warn:
    print("结论：能加载。提醒项不致命，但会让规则覆盖不全。")
    sys.exit(0)
print("结论：全绿。装的位置、frontmatter、命令、项目侧都对。")
print("      如果 AI 还是不遵守，那不是加载问题，是执行问题 → 用 audit-claims.sh 核它的交付报告。")
sys.exit(0)
PY
