#!/usr/bin/env bash
# build-check.sh —— 证明「编译真的过了」
#
# 为什么单独一条：
# audit-claims.sh 会核验「编译通过 / assembleDebug 成功」这类声称，
# 但在此之前**没有任何脚本写 build 留痕** —— 结果是诚实写「编译通过」的人
# 反而永远被判「无证据」。留痕必须由真的跑一次构建来产生。
#
# 用法：
#   ./scripts/build-check.sh                          # :app:assembleDebug
#   ./scripts/build-check.sh --task :app:assembleRelease
#   ./scripts/build-check.sh --task :app:lintDebug
#   ./scripts/build-check.sh --no-daemon              # CI 里用
#
# 退出码：0 构建成功；1 构建失败；2 环境不足（没有 gradlew / 没有 JDK）

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=_evidence.sh
source "$SCRIPT_DIR/_evidence.sh" 2>/dev/null || true

TASK=":app:assembleDebug"
EXTRA_ARGS=()

while [ $# -gt 0 ]; do
  case "$1" in
    --task) TASK="${2:-:app:assembleDebug}"; shift 2 ;;
    --task=*) TASK="${1#*=}"; shift ;;
    --no-daemon) EXTRA_ARGS+=("--no-daemon"); shift ;;
    --offline) EXTRA_ARGS+=("--offline"); shift ;;
    -h|--help) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

if [ ! -x "$ROOT/gradlew" ]; then
  echo "ERROR: 项目根没有可执行的 gradlew：$ROOT/gradlew" >&2
  echo "  这不是「构建失败」，是「没法验证」。报告里请写「未验证」，不要写「编译通过」。" >&2
  evidence_record "build" 2 "reason=no-gradlew" "task=$TASK"
  exit 2
fi

if ! command -v java >/dev/null 2>&1; then
  echo "ERROR: 没有 java（或不在 PATH 里），无法构建" >&2
  evidence_record "build" 2 "reason=no-java" "task=$TASK"
  exit 2
fi

LOG="$(mktemp)"
echo "== $TASK =="
( cd "$ROOT" && ./gradlew "$TASK" "${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}" ) > "$LOG" 2>&1
CODE=$?
tail -60 "$LOG"
rm -f "$LOG"

if [ "$CODE" = "0" ]; then
  echo
  echo "结论：构建成功（$TASK）。"
else
  echo
  echo "结论：构建失败（exit=$CODE）。日志已在上方，先修编译错误。"
fi

evidence_record "build" "$CODE" "task=$TASK" "gradlew=1"
exit "$CODE"
