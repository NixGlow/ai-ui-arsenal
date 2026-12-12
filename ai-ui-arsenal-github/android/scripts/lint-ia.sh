#!/usr/bin/env bash
# lint-ia.sh —— 信息架构静态检查（该不该有这个页面 / 入口该不该在这里）
#
# 为什么需要这一层：
#   lint-ui 查「API 怎么写」，ui-gate 查「像素长什么样」，
#   中间那层「这个页面该不该存在」一直是零机器检查。
#   而结构错了返工成本最高：视觉不对改一天，结构不对要重做。
#
# 用法：
#   ./scripts/lint-ia.sh                          # 默认扫 app/src/main/java
#   ./scripts/lint-ia.sh path/to/ui
#   ./scripts/lint-ia.sh . --max-depth 2          # 层级上限，默认 2
#   ./scripts/lint-ia.sh . --json                 # 机器可读
#
# 检查项（对应 product-ia 的硬规则）：
#   IA-1  同一屏被挂到 ≥2 个路由        → 一能力一入口
#   IA-2  设置页里出现跳转入口          → 设置页只放配置
#   IA-3  单击直接触发 download/delete  → 单击 ≠ 重操作
#   IA-4  死路由：定义了没人能走到      → 重构后遗留页面
#   IA-4  之外还有深度检查：
#   IA-5  导航深度 ≥3 层                → tab 一级 / 详情二级
#
# 只做静态分析：不编译、不运行、不需要设备、不需要截图。
# 项目里没有 NavHost 时直接跳过（输出 0 问题），不会误伤单页应用。
#
# 退出码：0 无 ERROR；1 有 ERROR（可接 pre-commit / CI）；2 参数错误

set -uo pipefail

# shellcheck source=_evidence.sh
source "$(dirname "$0")/_evidence.sh" 2>/dev/null || true

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECKER="$SCRIPT_DIR/ia_check.py"

SRC="app/src/main/java"
MAX_DEPTH=2
PASS_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --max-depth) MAX_DEPTH="${2:-2}"; shift 2 ;;
    --max-depth=*) MAX_DEPTH="${1#*=}"; shift ;;
    --json) PASS_ARGS+=("--json"); shift ;;
    --no-color) PASS_ARGS+=("--no-color"); shift ;;
    -h|--help)
      sed -n '2,28p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    -*) echo "未知参数：$1（用 --help 看用法）" >&2; exit 2 ;;
    *) SRC="$1"; shift ;;
  esac
done

if [ ! -d "$SRC" ]; then
  echo "ERROR: 目录不存在：$SRC" >&2
  echo "  多数 Android 工程是 app/src/main/java；单模块工程直接传 . " >&2
  exit 2
fi

if [ ! -f "$CHECKER" ]; then
  echo "ERROR: 缺少 ia_check.py（应与本脚本同目录）" >&2
  exit 2
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "ERROR: 需要 python3（本检查用 AST 级解析，纯 grep 做不到）" >&2
  exit 2
fi

# ── v3.9.5：0 个文件 ≠ 没有 NavHost ────────────────────────────────────
# 「项目里没有 NavHost 时跳过」是设计意图（单页应用不该被误伤）。
# 但「一个 .kt 都没扫到」是另一回事：路径错了、目录空了。
# 实测：对空目录跑，输出「没找到 NavHost / composable(route) 定义，跳过结构判定」exit 0，
# 报告里照写「lint-ia ERROR 0」，audit 也认。
KT_COUNT="$(find "$SRC" -name '*.kt' -type f 2>/dev/null | wc -l | tr -d ' ')"
if [ "$KT_COUNT" -eq 0 ]; then
  echo "ERROR: $SRC 下没有任何 .kt 文件" >&2
  echo "  这不是「没有 NavHost」，是没扫到东西。" >&2
  echo "  默认路径是 app/src/main/java；单模块工程直接传 ." >&2
  exit 2
fi

OUT="$(python3 "$CHECKER" "$SRC" --max-depth "$MAX_DEPTH" "${PASS_ARGS[@]+"${PASS_ARGS[@]}"}")"
CODE=$?
printf '%s\n' "$OUT"

# 留痕：把计数写进 .ui-evidence，供 audit-claims 核验「我跑过 IA 检查」
SUM_LINE="$(printf '%s\n' "$OUT" | grep '^IA_SUMMARY' | tail -1)"
if [ -n "$SUM_LINE" ]; then
  ERRS="$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*errors=\([0-9]*\).*/\1/p')"
  WRNS="$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*warns=\([0-9]*\).*/\1/p')"
  ROUTES="$(printf '%s\n' "$SUM_LINE" | sed -n 's/.*routes=\([0-9]*\).*/\1/p')"
  evidence_record "lint-ia" "$CODE" \
    "errors=${ERRS:-0}" "warns=${WRNS:-0}" "routes=${ROUTES:-0}" \
    "max_depth=$MAX_DEPTH" "target=$SRC"
fi

exit "$CODE"
