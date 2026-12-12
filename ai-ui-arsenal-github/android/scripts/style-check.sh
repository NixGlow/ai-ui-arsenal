#!/usr/bin/env bash
# style-check.sh —— 证明「改造真的发生了」
#
# 为什么需要这一层：
#   lint-ui 查「API 用得对不对」，ui-gate 查「画得好不好看」，
#   但两者都回答不了一个最基础的问题：**这一屏到底变了没有**。
#   实测过的真实交付：声称「改成 M3E」，文件列表页与改造前逐像素相同，
#   多选页只变了 0.6%，设置页只变了 7.4% —— 三道门禁全绿。
#
# 判据不看代码，看截图：
#   改造前每屏一张 → 改造后每屏一张 → 逐像素比。
#   0% 变化 = 没改；<1% = 肉眼不可辨；变化只集中在一条 = 只改了导航栏。
#
# 用法：
#   ./scripts/style-check.sh --before build/ui-baseline --after build/ui-shots
#   ./scripts/style-check.sh --before a --after b --style m3e --src app/src/main/java
#   ./scripts/style-check.sh --before a --after b --require-style --md build/restyle.md
#
# 退出码：
#   0  每屏都有实质改动
#   1  有页面只改了一小块
#   3  有页面等于没改（改造不成立）
#   2  参数错误 / 截图不足

set -uo pipefail

# shellcheck source=_evidence.sh
source "$(dirname "$0")/_evidence.sh" 2>/dev/null || true

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECKER="$SCRIPT_DIR/style_check.py"

BEFORE=""
AFTER=""
STYLE_LAYER="m3e"
SRC_DIR="app/src/main/java"
PASS_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --before) BEFORE="${2:-}"; shift 2 ;;
    --before=*) BEFORE="${1#*=}"; shift ;;
    --after) AFTER="${2:-}"; shift 2 ;;
    --after=*) AFTER="${1#*=}"; shift ;;
    --style) STYLE_LAYER="${2:-m3e}"; shift 2 ;;
    --style=*) STYLE_LAYER="${1#*=}"; shift ;;
    --src) SRC_DIR="${2:-app/src/main/java}"; shift 2 ;;
    --src=*) SRC_DIR="${1#*=}"; shift ;;
    --require-style) PASS_ARGS+=("--require-style"); shift ;;
    --allow-color-only) PASS_ARGS+=("--allow-color-only"); shift ;;
    --allow-single) PASS_ARGS+=("--allow-single"); shift ;;
    --md) PASS_ARGS+=("--md" "${2:-}"); shift 2 ;;
    --md=*) PASS_ARGS+=("--md" "${1#*=}"); shift ;;
    --json) PASS_ARGS+=("--json"); shift ;;
    --no-color) PASS_ARGS+=("--no-color"); shift ;;
    -h|--help)
      sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    -*) echo "未知参数：$1（用 --help 看用法）" >&2; exit 2 ;;
    *) echo "多余参数：$1（本脚本只比对两个目录）" >&2; exit 2 ;;
  esac
done

if [ -z "$BEFORE" ] || [ -z "$AFTER" ]; then
  echo "ERROR: 必须同时给 --before 与 --after" >&2
  echo "  改造前先拍一套基线：./scripts/ui-render.sh --out build/ui-baseline" >&2
  exit 2
fi

if [ ! -f "$CHECKER" ]; then
  echo "ERROR: 缺少 style_check.py（应与本脚本同目录）" >&2
  exit 2
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: 需要 python3 + Pillow（像素比对）" >&2
  exit 2
fi

# v3.9.4：签名统计不再依赖调用者「记得传参数」。
# 源码目录默认 app/src/main/java，风格层默认 m3e（本包的默认层）。
# 想放行「只换配色」必须显式 --allow-color-only，证据里会留 color_only=true。
OUT="$(python3 "$CHECKER" --before "$BEFORE" --after "$AFTER" \
       --style "$STYLE_LAYER" --src "$SRC_DIR" "${PASS_ARGS[@]+"${PASS_ARGS[@]}"}")"
CODE=$?
printf '%s\n' "$OUT"

SUM_LINE="$(printf '%s\n' "$OUT" | grep '^SUMMARY' | tail -1)"
STYLE_LINE="$(printf '%s\n' "$OUT" | grep '^STYLE_SUMMARY' | tail -1)"

# --json 模式没有 SUMMARY 行，改用 JSON 字段提取，否则证据会整条缺失
if [ -z "$SUM_LINE" ] && [ "${OUT:0:1}" = "{" ]; then
  KV="$(printf '%s\n' "$OUT" | python3 -c '
import json, sys
d = json.load(sys.stdin); s = d.get("style") or {}
kv = {
    "PAGES": d.get("pages", 0), "IDENT": d.get("identical", 0),
    "NEG": d.get("negligible", 0), "LOCAL": d.get("local", 0),
    "OKN": d.get("ok", 0), "ONLY1": 1 if d.get("only_one") else 0,
    "CATS": s.get("got", -1), "SCRS": s.get("screens", 0),
    "WITH": s.get("with_sig", 0), "NOSRC": 1 if s.get("no_src") else 0,
    "ANTI": s.get("anti_total", 0),
    "COLORONLY": 1 if d.get("allow_color_only") else 0,
}
print("\n".join("%s=%s" % (k, v) for k, v in kv.items()))
' 2>/dev/null || true)"
  while IFS='=' read -r _k _v; do
    [ -n "$_k" ] && printf -v "$_k" '%s' "$_v"
  done <<< "$KV"
fi

if [ -n "$SUM_LINE" ] || [ -n "$STYLE_LINE" ] || [ -n "${PAGES:-}" ]; then
  PAGES="${PAGES:-$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*pages=\([0-9]*\).*/\1/p')}"
  IDENT="${IDENT:-$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*identical=\([0-9]*\).*/\1/p')}"
  NEG="${NEG:-$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*negligible=\([0-9]*\).*/\1/p')}"
  LOCAL="${LOCAL:-$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*local=\([0-9]*\).*/\1/p')}"
  OKN="${OKN:-$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*ok=\([0-9]*\).*/\1/p')}"
  ONLY1="${ONLY1:-$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*only_one=\([0-9]*\).*/\1/p')}"
  CATS="${CATS:-$(printf '%s\n' "$STYLE_LINE" | sed -n 's/.*categories=\([0-9]*\).*/\1/p')}"
  SCRS="${SCRS:-$(printf '%s\n' "$STYLE_LINE" | sed -n 's/.*screens=\([0-9]*\).*/\1/p')}"
  WITH="${WITH:-$(printf '%s\n' "$STYLE_LINE" | sed -n 's/.*with_sig=\([0-9]*\).*/\1/p')}"
  NOSRC="${NOSRC:-$(printf '%s\n' "$STYLE_LINE" | sed -n 's/.*no_src=\([0-9]*\).*/\1/p')}"
  ANTI="${ANTI:-$(printf '%s\n' "$STYLE_LINE" | sed -n 's/.*anti=\([0-9]*\).*/\1/p')}"
  COLORONLY="${COLORONLY:-$(printf '%s\n' "$STYLE_LINE" | sed -n 's/.*color_only=\([0-9]*\).*/\1/p')}"
  # categories 空 = 没统计到签名，必须显式记 -1；
  # 记成空字符串会让 audit-claims 的「< 3 类」判据整条跳过。
  [ -z "$CATS" ] && CATS="-1"
  evidence_record "style-check" "$CODE" \
    "pages=${PAGES:-0}" "identical=${IDENT:-0}" "negligible=${NEG:-0}" \
    "local=${LOCAL:-0}" "ok=${OKN:-0}" \
    "categories=$CATS" "screens=${SCRS:-0}" "with_sig=${WITH:-0}" \
    "no_src=${NOSRC:-0}" "anti=${ANTI:-0}" \
    "color_only=${COLORONLY:-0}" "only_one=${ONLY1:-0}" \
    "style=$STYLE_LAYER" "src=$SRC_DIR" \
    "before=$BEFORE" "after=$AFTER"
fi

exit "$CODE"
