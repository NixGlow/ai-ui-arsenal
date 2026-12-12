#!/usr/bin/env bash
# gate-all.sh —— 一次跑完三道静态门禁，写一条汇总留痕
#
# 为什么需要它：
# 三道门禁分开跑，漏跑一道没人知道。报告写「门禁全过」时，
# audit-claims 只能逐条去凑证据；凑不齐就判失败，但失败原因往往是
# 「忘了跑」而不是「跑了没过」——两种情况的处置完全不同。
# 这个脚本把「全跑」变成一个动作，并留下一条可核对的汇总。
#
# 用法：
#   ./scripts/gate-all.sh
#   ./scripts/gate-all.sh --src app/src/main/java --shots build/ui-shots
#   ./scripts/gate-all.sh --style linear    # 显式指定风格层，透传给 lint-ui
#   ./scripts/gate-all.sh --strict-color    # 未举证的硬编码彩色直接判 ERROR，透传给 lint-ui
#   ./scripts/gate-all.sh --no-shots        # 还没渲染，跳过 ui-gate（汇总里记 skipped）
#
# 判定：三道全 exit=0 才算过。ui-gate 没截图（exit 2）也算没过。
#
# 退出码：0 全过；1 有一道没过；2 参数错误

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=_evidence.sh
source "$SCRIPT_DIR/_evidence.sh" 2>/dev/null || true

SRC="app/src/main/java"
SHOTS="build/ui-shots"
RUN_SHOTS=1
STYLE="auto"
STRICT_COLOR=0

while [ $# -gt 0 ]; do
  case "$1" in
    --src) SRC="${2:-app/src/main/java}"; shift 2 ;;
    --src=*) SRC="${1#*=}"; shift ;;
    --shots) SHOTS="${2:-build/ui-shots}"; shift 2 ;;
    --shots=*) SHOTS="${1#*=}"; shift ;;
    --style) STYLE="${2:-auto}"; shift 2 ;;
    --style=*) STYLE="${1#*=}"; shift ;;
    --no-shots) RUN_SHOTS=0; shift ;;
    --strict-color) STRICT_COLOR=1; shift ;;
    -h|--help) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

[ -d "$SRC" ] || { echo "ERROR: 源码目录不存在：$SRC" >&2; exit 2; }

IA=0; UI=0; GATE=0

echo "════════════════════════════════════════════════════════"
echo " 1/3  结构（lint-ia）"
echo "════════════════════════════════════════════════════════"
bash "$SCRIPT_DIR/lint-ia.sh" "$SRC" --no-color || IA=$?

echo
echo "════════════════════════════════════════════════════════"
echo " 2/3  写法（lint-ui）"
echo "════════════════════════════════════════════════════════"
# 风格层必须透传：Linear 项目按 M3E 规则跑会得到一堆假 ERROR（禁 tween 之类）。
UI_ARGS=("$SRC" --style "$STYLE")
[ "$STRICT_COLOR" -eq 1 ] && UI_ARGS+=(--strict-color)
bash "$SCRIPT_DIR/lint-ui.sh" "${UI_ARGS[@]}" || UI=$?

echo
echo "════════════════════════════════════════════════════════"
if [ "$RUN_SHOTS" = "0" ]; then
  echo " 3/3  像素（ui-gate）—— 已按 --no-shots 跳过"
else
  echo " 3/3  像素（ui-gate）"
fi
echo "════════════════════════════════════════════════════════"
if [ "$RUN_SHOTS" = "0" ]; then
  GATE="skip"
elif [ ! -d "$SHOTS" ]; then
  echo "ERROR: 找不到截图目录：$SHOTS"
  echo "  先跑 ./scripts/ui-render.sh，或加 --no-shots 显式跳过"
  GATE=2
else
  GATE_LOG="$(mktemp)"
  bash "$SCRIPT_DIR/ui-gate.sh" "$SHOTS" > "$GATE_LOG" 2>&1
  GATE=$?
  tail -40 "$GATE_LOG"
  rm -f "$GATE_LOG"
fi

CODE=0
[ "$IA" != "0" ] && CODE=1
[ "$UI" != "0" ] && CODE=1
[ "$GATE" != "0" ] && [ "$GATE" != "skip" ] && CODE=1

echo
echo "════════════════════════════════════════════════════════"
printf ' lint-ia=%s   lint-ui=%s   ui-gate=%s\n' "$IA" "$UI" "$GATE"
echo "════════════════════════════════════════════════════════"
if [ "$CODE" = "0" ]; then
  echo "结论：三道静态门禁全过。"
  [ "$GATE" = "skip" ] && echo "注意：ui-gate 被跳过，汇总里记的是 skipped —— 不能对外声称「门禁全过」。"
else
  echo "结论：有门禁没过。按上面的报错逐条修，修完重跑本脚本。"
fi

evidence_record "gate-all" "$CODE" \
  "lint_ia=$IA" "lint_ui=$UI" "ui_gate=$GATE" \
  "style=$STYLE" "src=$SRC" "shots=$SHOTS"

exit "$CODE"
