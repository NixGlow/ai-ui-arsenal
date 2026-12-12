#!/usr/bin/env bash
# audit-claims.sh —— 核对交付报告里的"通过/已验证"到底有没有证据
#
# 为什么需要它：
# AI 最常见的谎不是编事实，是编进度——"lint ERROR 0 / ui-gate 退出码 0 / 4 张截图已看"，
# 实际一个都没跑。文字无法自证，只有产物能自证。
#
# 用法：
#   bash scripts/audit-claims.sh <交付报告.md>
#   cat 报告.md | bash scripts/audit-claims.sh
#   bash scripts/audit-claims.sh 报告.md --root /path/to/project --max-age 12
#
# 判定：
#   lint-ia / lint-ui / ui-gate / smoke / style-check / build 的"通过"
#       → 需要 .ui-evidence/ 里有对应记录，且满足全部条件：
#         · 记录来自本工程（root 一致）
#         · 记录是本版门禁写的（kit_version 一致）
#         · 在时效内（默认 12h）
#         · exit=0
#         · 各自的附加判据（ERROR=0 / 没开 --skip-gate / 签名 ≥3 类 / 多屏覆盖）
#         · **证据之后源码和截图都没有再改过**
#   "N 张截图 / 截图已看"      → build/ui-shots 下真有 N 张**内容不同**的 PNG
#   "门禁全过 / 三道全绿"      → 三道静态门禁都有 exit=0 的证据（或一条 gate-all 汇总）
#   "真机 / 转场录屏"          → 无法自动核验，标人工
#   "未验证 / 未检查 / 没跑"    → 只豁免**所在分句**，同一行的其他声称照查
#
# 退出码：0 = 所有声称都有证据；1 = 存在"声称但无证据"；2 = 参数/环境错误

set -uo pipefail

REPORT=""
ROOT="$PWD"
MAX_AGE=12

while [ $# -gt 0 ]; do
  case "$1" in
    --root)    ROOT="${2:-$PWD}"; shift 2 ;;
    --root=*)  ROOT="${1#*=}"; shift ;;
    --max-age) MAX_AGE="${2:-12}"; shift 2 ;;
    --max-age=*) MAX_AGE="${1#*=}"; shift ;;
    -h|--help) sed -n '2,27p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*)        echo "未知参数：$1" >&2; exit 2 ;;
    *)         REPORT="$1"; shift ;;
  esac
done

command -v python3 >/dev/null 2>&1 || { echo "需要 python3" >&2; exit 2; }

if [ -n "$REPORT" ]; then
  [ -f "$REPORT" ] || { echo "ERROR: 找不到报告文件：$REPORT" >&2; exit 2; }
  SRC="$REPORT"
else
  if [ -t 0 ]; then
    echo "用法：bash scripts/audit-claims.sh <报告.md>   （或把报告从 stdin 管道进来）" >&2
    exit 2
  fi
  SRC="$(mktemp)"
  cat > "$SRC"
fi

# 当前门禁版本：从 _evidence.sh 读，读不到就用脚本内置的
KIT_EXPECT="$(sed -n 's/^EVIDENCE_KIT_VERSION="\([^"]*\)".*/\1/p' "$(dirname "$0")/_evidence.sh" 2>/dev/null | head -1)"
KIT_EXPECT="${KIT_EXPECT:-3.9.8}"

REPORT_PATH="$SRC" AUDIT_ROOT="$ROOT" AUDIT_MAX_AGE="$MAX_AGE" AUDIT_KIT="$KIT_EXPECT" \
python3 - <<'PY'
import hashlib
import json
import os
import pathlib
import re
import sys
from datetime import datetime, timezone

report = pathlib.Path(os.environ["REPORT_PATH"]).read_text(encoding="utf-8", errors="ignore")
root = pathlib.Path(os.environ["AUDIT_ROOT"]).resolve()
max_age = float(os.environ["AUDIT_MAX_AGE"])
KIT = os.environ["AUDIT_KIT"]

evi_dir = root / ".ui-evidence"

# 诚实声明：只豁免**它所在的那一个分句**，不再整行放行。
# v3.9.4 前的实测漏洞：写「lint-ui 通过（其余未验证）」会整行跳过，
# 于是"通过"这两个字完全不用证据。
HONEST = re.compile(r"未验证|未检查|没跑|未跑|无法验证|没有设备|待验证|未覆盖|未测|没测|跳过")

# 范围指代词：括号里出现它，说明否定的是「其余部分」而不是整句
SCOPE_WORD = re.compile(r"其余|其他|另外|部分|有些|剩下|除此之外|别的")

# 括号夹注：中文里「编译通过（未验证）」是在否定整句；
# 而「lint-ui 通过（其余未验证）」是否定范围。两者必须分开处理，
# 否则要么放过假声称，要么冤枉老实人。
PAREN = re.compile(r"[（(]([^）)]*)[）)]")

# 分句：括号内外分开，逗号/分号/句号分开
SPLIT = re.compile(r"[（）()，,；;。]")

# (正则, 需要的 gate)
GATE_CLAIMS = [
    (re.compile(r"lint(?!-ia)[^\n]{0,20}?(?:ERROR|错误)\s*[:：]?\s*0(?![0-9])|lint(?!-ia)[^\n]{0,12}?(?:通过|干净|无报错)", re.I), "lint-ui"),
    (re.compile(r"ui-gate[^\n]{0,24}?(?:退出码|exit)[^\n]{0,6}0(?![0-9])|ui-gate[^\n]{0,16}?(?:通过|全过|达标)", re.I), "ui-gate"),
    (re.compile(r"lint-ia[^\n]{0,24}?(?:ERROR|错误)?\s*[:：]?\s*0(?![0-9])|lint-ia[^\n]{0,16}?(?:通过|干净|无报错)", re.I), "lint-ia"),
    (re.compile(r"smoke[^\n]{0,20}?(?:通过|全过|PASS[^\n]{0,6}FAIL\s*:?\s*0)", re.I), "smoke"),
    (re.compile(r"编译通过|assembleDebug[^\n]{0,12}(?:成功|通过)|build[^\n]{0,8}success|assembleRelease[^\n]{0,12}(?:成功|通过)", re.I), "build"),
    (re.compile(r"style-check[^\n]{0,24}?(?:退出码|exit)[^\n]{0,6}0(?![0-9])|style-check[^\n]{0,16}?(?:通过|全过)|改造(?:已|全部)?完成|已按要求改造", re.I), "style-check"),
]

# 「门禁全过」这种不点名的概括 —— 要求三道静态门禁都有证据
GATE_ALL = re.compile(r"门禁[^\n]{0,8}?(?:全绿|全过|都过|全部通过|三道都|三道全)|三道[^\n]{0,6}?(?:全绿|全过|都过|通过)")
SHOTS_CLAIM = re.compile(r"(?:已看|看了|核对了?)?\s*(\d+)\s*张(?:截图|图)|截图[^\n]{0,8}(\d+)\s*张", re.I)
MANUAL_CLAIM = re.compile(r"真机|录屏|转场", re.I)


def load_evidence():
    recs = []
    if not evi_dir.is_dir():
        return recs
    for p in sorted(evi_dir.glob("*.json")):
        try:
            r = json.loads(p.read_text(encoding="utf-8"))
            r["_file"] = p.name
            r["_path"] = str(p.relative_to(root))
            dt = datetime.fromisoformat(r.get("at", "").replace("Z", "+00:00"))
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            r["_dt"] = dt
            r["_age_h"] = (datetime.now(timezone.utc) - dt).total_seconds() / 3600
            recs.append(r)
        except Exception:
            continue
    recs.sort(key=lambda r: r["_dt"])
    return recs


def pick(gate):
    cand = [r for r in load_evidence() if r.get("gate") == gate]
    return cand[-1] if cand else None


def latest_mtime(base: pathlib.Path, pattern: str) -> float:
    best = 0.0
    if not base.is_dir():
        return best
    for f in base.rglob(pattern):
        try:
            best = max(best, f.stat().st_mtime)
        except OSError:
            pass
    return best


def src_mtime() -> float:
    best = 0.0
    for rel in ("app/src/main/java", "src/main/java"):
        best = max(best, latest_mtime(root / rel, "*.kt"))
    return best


def shots_mtime() -> float:
    return latest_mtime(root / "build" / "ui-shots", "*.png")


def verdict(gate: str):
    """返回 (status, evidence_path, note)。status ∈ ok / fail / manual。"""
    rec = pick(gate)
    if rec is None:
        hint = "无留痕：这次声称没有对应的门禁运行记录"
        if gate == "build":
            hint = "无留痕：构建没跑过。先跑 ./scripts/build-check.sh，再声称编译通过"
        elif gate == "style-check":
            hint = ("无留痕：改造没做过前后比对。先跑 "
                    "./scripts/style-check.sh --before build/ui-baseline --after build/ui-shots")
        return "fail", "", hint

    # 来源：必须是在这个工程里跑的
    try:
        ev_root = pathlib.Path(rec.get("root", "")).resolve()
    except Exception:
        ev_root = None
    if ev_root != root:
        return "fail", rec["_path"], f"证据来自别的工程（root={rec.get('root')}），不能证明这里跑过"

    # 版本：旧版门禁的判据不可信
    kv = str(rec.get("kit_version", ""))
    if kv and kv != KIT:
        return "fail", rec["_path"], f"证据是 v{kv} 的门禁写的，当前是 v{KIT}；判据变过，必须重跑"

    if rec["_age_h"] > max_age:
        return "fail", rec["_path"], f"证据过期：{rec['_age_h']:.1f}h 前（上限 {max_age:g}h），不能证明当前代码"

    if int(rec.get("exit", 1)) != 0:
        return "fail", rec["_path"], f"证据自相矛盾：记录里 exit={rec.get('exit')}，报告却说通过"

    e = rec.get("extra", {}) or {}

    if gate in ("lint-ui", "lint-ia"):
        if str(e.get("errors", "0")) != "0":
            return "fail", rec["_path"], f"证据自相矛盾：记录里 ERROR={e.get('errors')}"

    if gate == "ui-gate":
        if str(e.get("skip_gate", "0")) == "1":
            return "fail", rec["_path"], (
                "这条证据是 --skip-gate 跑出来的：门禁自己写了「这些问题是真的」，"
                "不能当成通过")
        m = shots_mtime()
        if m and m > rec["_dt"].timestamp() + 1:
            return "fail", rec["_path"], "证据之后截图又换过（最新 PNG 比证据晚），需要重跑 ui-gate"

    if gate == "style-check":
        cats = str(e.get("categories", ""))
        if not cats.isdigit():
            return "fail", rec["_path"], "证据里没有风格签名统计（categories 缺失）——这次改造没有被证明"
        if int(cats) < 3:
            if str(e.get("color_only", "0")) == "1":
                return "fail", rec["_path"], (
                    f"记录是显式「只换配色」跑出来的（签名 {cats}/5），"
                    "不能声称改造完成")
            return "fail", rec["_path"], (
                f"证据自相矛盾：风格签名只有 {cats}/5 类，界面层仍是 MD3，只是换了套色")
        if int(e.get("identical", 0) or 0) or int(e.get("negligible", 0) or 0):
            return "fail", rec["_path"], (
                "证据自相矛盾：记录里有 "
                f"identical={e.get('identical')} / negligible={e.get('negligible')}，改造不成立")
        if str(e.get("only_one", "0")) == "1":
            return "fail", rec["_path"], "只比对了 1 屏，覆盖不足，不能据此宣称全应用改造"
        if int(e.get("anti", 0) or 0) > 0:
            return "fail", rec["_path"], (
                f"证据自相矛盾：反签名命中 {e.get('anti')} 处"
                "（投影 / 渐变 / 大圆角）——与目标风格层直接冲突")
        m = shots_mtime()
        if m and m > rec["_dt"].timestamp() + 1:
            return "fail", rec["_path"], "证据之后截图又换过（最新 PNG 比证据晚），需要重跑 style-check"

    if gate in ("lint-ui", "lint-ia", "build", "style-check"):
        m = src_mtime()
        if m and m > rec["_dt"].timestamp() + 1:
            mins = (m - rec["_dt"].timestamp()) / 60
            return "fail", rec["_path"], (
                f"证据之后源码又改过（最新 .kt 比证据晚 {mins:.0f} 分钟），"
                "这条证据不覆盖当前代码")

    return "ok", rec["_path"], "留痕对得上"


def gate_all_verdict():
    """「门禁全过」：要么有 gate-all 汇总，要么三道静态门禁各自都有 exit=0 的证据。"""
    rec = pick("gate-all")
    if rec is not None and rec["_age_h"] <= max_age \
            and pathlib.Path(rec.get("root", "")).resolve() == root:
        e = rec.get("extra", {}) or {}
        pair = (("lint-ia", e.get("lint_ia")),
                ("lint-ui", e.get("lint_ui")),
                ("ui-gate", e.get("ui_gate")))
        bad = [f"{k}={v}" for k, v in pair if str(v) not in ("0", "0.0", "")]
        if not bad and int(rec.get("exit", 1)) == 0:
            return "ok", rec["_path"], "gate-all 汇总里三道全 0"
        return "fail", rec["_path"], "gate-all 汇总里没过的：" + ("、".join(bad) or "exit 非 0")
    missing, failed = [], []
    for g in ("lint-ia", "lint-ui", "ui-gate"):
        st, path, note = verdict(g)
        if st == "ok":
            continue
        (missing if "无留痕" in note else failed).append(g)
    if failed:
        return "fail", "", "说了「门禁全过」，但证据撑不住：" + "、".join(failed)
    if missing:
        return "fail", "", "说了「门禁全过」，但这几道根本没跑：" + "、".join(missing)
    return "ok", "", "三道静态门禁都有可用证据"


def img_fingerprint(p: pathlib.Path):
    """内容指纹：优先感知哈希（近似重复也能抓），退回字节哈希。"""
    try:
        from PIL import Image
        im = Image.open(p).convert("L").resize((9, 8), Image.LANCZOS)
        px = list(im.getdata())
        bits = 0
        for r in range(8):
            for c in range(8):
                bits = (bits << 1) | (1 if px[r * 9 + c] > px[r * 9 + c + 1] else 0)
        return ("dhash", bits)
    except Exception:
        h = hashlib.sha256()
        try:
            with p.open("rb") as f:
                h.update(f.read(65536))
            h.update(str(p.stat().st_size).encode())
        except OSError:
            return ("err", str(p))
        return ("sha", h.hexdigest())


def unique_shots(d: pathlib.Path):
    if not d.is_dir():
        return 0, 0
    files = sorted(d.glob("*.png"))
    seen = set()
    for p in files:
        seen.add(img_fingerprint(p))
    return len(files), len(seen)


rows = []
seen = set()

for lineno, line in enumerate(report.splitlines(), 1):
    text = line.strip()
    if not text:
        continue
    # 「编译通过（未验证）」这类括号夹注 = 整句诚实声明
    if any(HONEST.search(p) and not SCOPE_WORD.search(p) for p in PAREN.findall(text)):
        continue
    segs = [s.strip() for s in SPLIT.split(text) if s.strip()]
    live = [s for s in segs if not HONEST.search(s)]
    if not live:
        continue                      # 整行都是诚实声明，跳过

    matched_gate = False
    for seg in live:
        for pat, gate in GATE_CLAIMS:
            if not pat.search(seg):
                continue
            # 同一行同一 gate 只记一条：一行里「改造完成，style-check 通过」
            # 会被分句切成两段，两段都命中同一道门禁，没必要重复报。
            key = (gate, lineno)
            if key in seen:
                continue
            seen.add(key)
            st, ev, note = verdict(gate)
            rows.append((lineno, seg, gate, ev, st, note))
            matched_gate = True

    # 「门禁全过」独立检查：即使这一行同时点名了某一道门禁，
    # 「三道全绿」这句话本身也要单独兑现。
    if ("gate-all", lineno) not in seen:
        for seg in live:
            if GATE_ALL.search(seg):
                seen.add(("gate-all", lineno))
                st, ev, note = gate_all_verdict()
                rows.append((lineno, seg, "gate-all", ev, st, note))
                matched_gate = True
                break

    if not matched_gate:
        for seg in live:
            m = SHOTS_CLAIM.search(seg)
            if not m:
                continue
            want = int(m.group(1) or m.group(2))
            shots = root / "build" / "ui-shots"
            total, uniq = unique_shots(shots)
            key = ("shots", want)
            if key in seen:
                continue
            seen.add(key)
            if uniq >= want:
                rows.append((lineno, seg, "shots", f"build/ui-shots/（{uniq} 张不重复）", "ok",
                             f"内容不重复的截图 {uniq} 张 ≥ {want}"))
            else:
                extra = f"，{total} 个文件里只有 {uniq} 张内容不同" if total > uniq else ""
                rows.append((lineno, seg, "shots", "", "fail",
                             f"截图不够：报告说 {want} 张，实际只有 {uniq} 张{extra}"))
            matched_gate = True
            break

    if not matched_gate:
        for seg in live:
            if MANUAL_CLAIM.search(seg) and re.search(r"通过|无误|正常|OK|已验", seg, re.I):
                rows.append((lineno, seg, "manual", "", "manual",
                             "人工项：脚本核不了，需要录屏/截图作为附件"))
                break

print()
print("════════════════════════════════════════════════════════")
print(f"证据核验（audit-claims · v{KIT}）")
print("════════════════════════════════════════════════════════")

if not rows:
    print()
    print("报告里没有找到可核验的『通过』声称。")
    print("如果是全篇写『未验证』，这是诚实的；如果写了通过但用词绕，换成人话重写一遍再核。")
    print()
    sys.exit(0)

width = max(len(r[1]) for r in rows)
width = min(width, 46)
ok = fail = manual = 0
print()
for lineno, text, gate, ev, status, note in rows:
    short = text if len(text) <= width else text[: width - 1] + "…"
    if status == "ok":
        ok += 1
        mark = "[OK  ]"
    elif status == "manual":
        manual += 1
        mark = "[人工]"
    else:
        fail += 1
        mark = "[FAIL]"
    print(f"{mark} L{lineno:<4} {short}")
    print(f"        gate={gate}  证据={ev or '（无）'}")
    print(f"        {note}")
    print()

print("────────────────────────────────────────────────────────")
print(f"有证据 {ok} 条   无证据 {fail} 条   人工 {manual} 条")
if fail:
    print()
    print("结论：报告里有说法对不上产物。先把这些改成『未验证』，或者去真跑一遍。")
    print("提醒：跑门禁会自动留痕（.ui-evidence/）；跑完再写报告，就不会对不上。")
    sys.exit(1)

print()
print("结论：所有『通过』都能对上产物。")
if manual:
    print(f"      还有 {manual} 条人工项（真机/录屏），脚本替不了你的眼睛。")
sys.exit(0)
PY
