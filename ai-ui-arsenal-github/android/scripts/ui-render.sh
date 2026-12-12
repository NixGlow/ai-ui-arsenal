#!/usr/bin/env bash
# ui-render.sh —— 把 Compose 界面渲染成 PNG，供 AI 与人眼验收
#
# 用途：让 AI 看见自己写出来的界面。这是「约束」之外的「回路」。
#
# 支持两种后端，按项目自动探测（优先级 Roborazzi > Paparazzi）：
#   roborazzi  :app:recordRoborazziDebug   → app/build/outputs/roborazzi/*.png
#   paparazzi  :app:recordPaparazziDebug   → app/src/test/snapshots/images/*.png
#
# 两者产出路径不同，本脚本负责**归一化**：渲染完统一复制到 <项目>/build/ui-shots/，
# 下游 ui-gate.sh 只认这个目录 —— 度量层完全不感知后端差异。
#
# 用法：
#   ./ui-render.sh                          # 自动探测后端 + 模块
#   ./ui-render.sh --module app             # 指定模块（默认 app）
#   ./ui-render.sh --backend paparazzi       # 强制后端
#   ./ui-render.sh --task :app:recordRoborazziDebug   # 完全自定义任务
#   ./ui-render.sh --list                   # 列出探测到的后端
#   ./ui-render.sh --help
#
# 退出码：0 渲染成功；2 环境/参数错误；3 渲染任务失败

set -uo pipefail

MODULE="app"
BACKEND=""       # 空 = 自动探测
TASK=""          # 空 = 按后端推导
LIST_ONLY=0
OUT_DIR=""       # 空 = <项目根>/build/ui-shots

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

while [ $# -gt 0 ]; do
  case "$1" in
    --module) MODULE="${2:-app}"; shift 2 ;;
    --module=*) MODULE="${1#*=}"; shift ;;
    --backend) BACKEND="${2:-}"; shift 2 ;;
    --backend=*) BACKEND="${1#*=}"; shift ;;
    --task) TASK="${2:-}"; shift 2 ;;
    --task=*) TASK="${1#*=}"; shift ;;
    --out) OUT_DIR="${2:-}"; shift 2 ;;
    --out=*) OUT_DIR="${1#*=}"; shift ;;
    --list) LIST_ONLY=1; shift ;;
    -h|--help)
      sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) echo "未知参数：$1（用 --help 看用法）"; exit 2 ;;
  esac
done

[ -z "$OUT_DIR" ] && OUT_DIR="$ROOT/build/ui-shots"

# ---------------------------------------------------------------- 探测

# 在 gradle 脚本里找插件标记
detect_backend() {
  local files=(
    "$ROOT/settings.gradle.kts" "$ROOT/settings.gradle"
    "$ROOT/build.gradle.kts" "$ROOT/build.gradle"
    "$ROOT/gradle/libs.versions.toml"
    "$ROOT/$MODULE/build.gradle.kts" "$ROOT/$MODULE/build.gradle"
    "$ROOT/app/build.gradle.kts" "$ROOT/app/build.gradle"
  )
  local f
  for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    if grep -qi "roborazzi" "$f"; then echo "roborazzi"; return 0; fi
  done
  for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    if grep -qi "paparazzi" "$f"; then echo "paparazzi"; return 0; fi
  done
  return 1
}

DETECTED="$(detect_backend || true)"

if [ "$LIST_ONLY" -eq 1 ]; then
  echo "项目根：$ROOT"
  echo "探测到后端：${DETECTED:-（无）}"
  echo ""
  echo "可用任务："
  if [ -n "$DETECTED" ]; then
    echo "  $DETECTED → :$MODULE:record${DETECTED^}Debug"
  fi
  echo ""
  echo "未探测到后端时，需要在项目里加其一："
  echo "  Roborazzi  插件 io.github.takahirom.roborazzi"
  echo "  Paparazzi  插件 app.cash.paparazzi"
  exit 0
fi

# 决定后端
if [ -z "$BACKEND" ]; then
  BACKEND="$DETECTED"
fi

if [ -z "$BACKEND" ]; then
  cat >&2 <<EOF
ERROR: 未探测到截图渲染后端。

在 $ROOT 的 gradle 配置里加其一：

  # Roborazzi（推荐 —— 走 Robolectric，不顶 Kotlin 插件版本）
  plugins { id("io.github.takahirom.roborazzi") version "<ver>" }
  dependencies { testImplementation("io.github.takahirom.roborazzi:roborazzi:<ver>") }

  # Paparazzi（会顶 kotlin-gradle-plugin 到 2.0.21，注意 Kotlin 版本）
  plugins { id("app.cash.paparazzi") version "<ver>" }

也可以显式指定：./ui-render.sh --backend roborazzi
EOF
  exit 2
fi

case "$BACKEND" in
  roborazzi) DEFAULT_TASK=":$MODULE:recordRoborazziDebug"; SRC_DIR="$ROOT/$MODULE/build/outputs/roborazzi" ;;
  paparazzi) DEFAULT_TASK=":$MODULE:recordPaparazziDebug"; SRC_DIR="$ROOT/$MODULE/src/test/snapshots/images" ;;
  *) echo "ERROR: 未知后端 '$BACKEND'（可选 roborazzi / paparazzi）"; exit 2 ;;
esac

[ -z "$TASK" ] && TASK="$DEFAULT_TASK"

# ---------------------------------------------------------------- 预检

if [ -z "${GRADLE_CMD:-}" ] && [ ! -f "$ROOT/gradlew" ] && ! command -v gradle >/dev/null 2>&1; then
  echo "ERROR: 找不到 gradlew，也没有 gradle 在 PATH 里（项目根 $ROOT）" >&2
  exit 2
fi

# Paparazzi 的 Kotlin 版本坑：它会把 kotlin-gradle-plugin 顶到 2.0.21
if [ "$BACKEND" = "paparazzi" ]; then
  KOTLIN_VER="$(grep -rhoE 'kotlin[^"]*"?\s*=\s*"[0-9.]+"' \
      "$ROOT/gradle/libs.versions.toml" "$ROOT/build.gradle.kts" "$ROOT/$MODULE/build.gradle.kts" \
      2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
  if [ -n "$KOTLIN_VER" ] && [ "$KOTLIN_VER" != "2.0.21" ] && [ "${KOTLIN_VER%%.*}" != "2" ]; then
    echo "WARN: Paparazzi 需要 Kotlin 2.0.21，当前项目是 $KOTLIN_VER。" >&2
    echo "      Paparazzi 会把 kotlin-gradle-plugin 顶到 2.0.21，" >&2
    echo "      与低版本 Kotlin 不兼容。建议改用 Roborazzi。" >&2
  fi
fi

# ---------------------------------------------------------------- 渲染

echo "后端    ：$BACKEND"
echo "任务    ：$TASK"
echo "输出目录：$OUT_DIR"
echo ""

cd "$ROOT" || exit 2

GRADLE_ARGS=(--no-daemon)
# --offline 只在显式要求时加。
# GRADLE_OPTS 是给 Gradle 的 JVM 参数（如 -Xmx2g），拿它当 offline 开关，
# 会让"设了内存参数"的项目莫名其妙断网、依赖下载失败。
if [ "${UI_RENDER_OFFLINE:-0}" = "1" ]; then GRADLE_ARGS+=(--offline); fi

# gradlew 优先；没有就用 PATH 里的 gradle（沙箱里常见）
# GRADLE_CMD 可以强制指定，例如 GRADLE_CMD="/opt/gradle/bin/gradle"
if [ -n "${GRADLE_CMD:-}" ]; then
  read -r -a GRADLE_ARR <<< "$GRADLE_CMD"
elif [ -f "$ROOT/gradlew" ] && [ -x "$ROOT/gradlew" ]; then
  GRADLE_ARR=("$ROOT/gradlew")
elif command -v gradle >/dev/null 2>&1; then
  GRADLE_ARR=(gradle)
else
  echo "ERROR: 找不到 gradlew，也没有 gradle 在 PATH 里。" >&2
  echo "  装一个，或者把 gradlew 放进项目根。" >&2
  echo "  也可以指定：GRADLE_CMD=/path/to/gradle ./scripts/ui-render.sh" >&2
  exit 2
fi

echo "构建命令：${GRADLE_ARR[*]}"

if ! "${GRADLE_ARR[@]}" "${GRADLE_ARGS[@]}" "$TASK"; then
  echo ""
  echo "ERROR: 渲染任务 '$TASK' 失败。" >&2
  echo "  常见原因：" >&2
  echo "    - 还没写 @Preview / @Screenshot 测试（后端需要一个渲染入口）" >&2
  echo "    - 依赖没下载（去掉 --offline 重试）" >&2
  echo "    - Paparazzi 的 Kotlin 版本不匹配（见上方 WARN）" >&2
  exit 3
fi

# ---------------------------------------------------------------- 归一化

if [ ! -d "$SRC_DIR" ]; then
  echo "ERROR: 渲染任务成功但没找到产物目录：$SRC_DIR" >&2
  exit 3
fi

mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR"/*.png 2>/dev/null

COUNT=$(find "$SRC_DIR" -name "*.png" -type f | wc -l | tr -d ' ')
if [ "$COUNT" -eq 0 ]; then
  echo "ERROR: $SRC_DIR 下没有 PNG。渲染任务可能没有产出任何截图。" >&2
  exit 3
fi

find "$SRC_DIR" -name "*.png" -type f -exec cp {} "$OUT_DIR"/ \;

echo ""
echo "渲染完成：$COUNT 张 → $OUT_DIR"

# 缩略图：200px / 灰度 / 九宫格，给「眯眼看」用。
# 失败不阻塞渲染 —— 但缺了这一步，层级就只剩门禁的数字可看。
THUMB_DIR="$(cd "$OUT_DIR/.." && pwd)/ui-thumbs"
if command -v python3 >/dev/null 2>&1 && python3 -c "import PIL" 2>/dev/null; then
  python3 "$(dirname "$0")/thumb.py" "$OUT_DIR" --out "$THUMB_DIR" --grid >/dev/null 2>&1 \
    && echo "缩略图：$COUNT 组 → $THUMB_DIR" \
    || echo "WARN: 缩略图生成失败（不影响渲染结果）" >&2
fi

echo ""
echo "下一步："
echo "  1. 【必须】Read $THUMB_DIR/*.thumb.png，回答 android-ui-visual §2.2 三问"
echo "     —— 门禁给异常点，缩略图给'第一眼落在哪'"
echo "  2. 跑门禁：./ui-gate.sh $OUT_DIR"
echo ""
echo "看图顺序建议：浅色竖屏 → 深色竖屏 → 横屏 → 空状态"
