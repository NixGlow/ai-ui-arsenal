#!/usr/bin/env bash
# _evidence.sh —— 门禁留痕（被各门禁脚本 source，不单独运行）
#
# 为什么需要这一层：
# AI 的主要失效模式不是"不知道规则"，而是"声称跑过了，其实没跑"。
# 规则写了但不留痕 → 无法核验 → 等于没有规则。
# 所以每个门禁跑完都往 .ui-evidence/ 写一条，audit-claims.sh 拿它核对交付报告里的话。
#
# 约定：
#   .ui-evidence/<gate>-<YYYYmmddTHHMMSS>.json   每次运行一条
#   .ui-evidence/index.tsv                       追加索引（人肉 grep 用）
#
# 原则：留痕失败绝不影响门禁结论。写不了日志不是判失败的理由。

EVIDENCE_KIT_VERSION="3.9.13"

# 从某个目录向上找工程根（settings.gradle / package.json / .git），找不到就用它自己
_evidence_root() {
  local d="${1:-$PWD}"
  d="$(cd "$d" 2>/dev/null && pwd)" || d="$PWD"
  local probe="$d" i=0
  while [ "$i" -lt 6 ]; do
    if [ -f "$probe/settings.gradle.kts" ] || [ -f "$probe/settings.gradle" ] \
       || [ -f "$probe/package.json" ] || [ -d "$probe/.git" ]; then
      printf '%s\n' "$probe"; return 0
    fi
    [ "$probe" = "/" ] && break
    probe="$(dirname "$probe")"
    i=$((i + 1))
  done
  printf '%s\n' "$d"
}

# evidence_record <gate> <exit_code> [key=value ...]
evidence_record() {
  local gate="${1:-unknown}"; shift || true
  local code="${1:-0}"; shift || true
  command -v python3 >/dev/null 2>&1 || return 0

  local root="${EVIDENCE_ROOT:-$(_evidence_root)}"
  local dir="$root/.ui-evidence"
  mkdir -p "$dir" 2>/dev/null || return 0

  local ts iso out
  # 同一秒里连跑两个门禁会互相覆盖（v3.9.4 修）：文件名追加毫秒 + PID
  ts="$(date +%Y%m%dT%H%M%S)"
  local uniq
  uniq="$(date +%N 2>/dev/null | cut -c1-3)-$$"
  iso="$(date -Iseconds 2>/dev/null || date +%Y-%m-%dT%H:%M:%S%z)"
  out="$dir/$gate-$ts-$uniq.json"

  GATE="$gate" CODE="$code" ISO="$iso" ROOT="$root" OUT="$out" \
  KIT="$EVIDENCE_KIT_VERSION" EXTRA="$*" \
  python3 - <<'PY' 2>/dev/null || return 0
import json, os, pathlib, subprocess

def sh(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True,
                              timeout=5).stdout.strip()
    except Exception:
        return ""

extra = {}
for kv in os.environ.get("EXTRA", "").split():
    if "=" in kv:
        k, v = kv.split("=", 1)
        extra[k] = v

rec = {
    "gate": os.environ["GATE"],
    "exit": int(os.environ.get("CODE") or 0),
    "at": os.environ["ISO"],
    "root": os.environ["ROOT"],
    "cwd": os.getcwd(),
    "git_rev": sh("git rev-parse --short HEAD"),
    "git_dirty": bool(sh("git status --porcelain")),
    "kit_version": os.environ.get("KIT", ""),
    "extra": extra,
}
p = pathlib.Path(os.environ["OUT"])
p.write_text(json.dumps(rec, ensure_ascii=False, indent=2), encoding="utf-8")

idx = p.parent / "index.tsv"
with idx.open("a", encoding="utf-8") as f:
    f.write(f'{rec["at"]}\t{rec["gate"]}\t{rec["exit"]}\t{p.name}\t'
            f'{rec["git_rev"]}\t{rec["cwd"]}\n')

# 只留最近 60 条，避免长期项目里越积越多
files = sorted(p.parent.glob("*.json"))
for old in files[:-60]:
    try:
        old.unlink()
    except Exception:
        pass

# index.tsv 也跟着裁，别让它无限长
try:
    lines = idx.read_text(encoding="utf-8").splitlines()
    if len(lines) > 200:
        idx.write_text("\n".join(lines[-200:]) + "\n", encoding="utf-8")
except Exception:
    pass
PY
  return 0
}

# evidence_latest <gate> → 打印最新一条的路径（没有就打印空）
evidence_latest() {
  local gate="${1:-}"
  local dir="${EVIDENCE_ROOT:-$(_evidence_root)}/.ui-evidence"
  [ -d "$dir" ] || return 1
  ls -1t "$dir/$gate"-*.json 2>/dev/null | head -1
}
