#!/usr/bin/env bash
# package.sh —— 打包交付 zip
#
# 为什么要有这个脚本：
#   zip 默认无视 .gitignore，而跑一次 test_measure.py 会在 kit 里生成
#   android/build/measure-test/*.png（18 张）。手工 `zip -r` 会把它们
#   一起压进去——上一版交付包就混进了 20 个 build 条目。
#
# 用法：
#   bash scripts/package.sh              # 输出到 ../../output/ai-ui-arsenal-vX.Y.zip
#   OUT=/path/to/out.zip bash scripts/package.sh
#
# 注意：必须在**包目录的父目录**执行 zip，才能保住顶层目录名
# （否则 README 里的 `unzip && cd ai-ui-arsenal-vX.Y` 会断）。

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PARENT="$(dirname "$ROOT")"
NAME="$(basename "$ROOT")"

OUT="${OUT:-$PARENT/../output/$NAME.zip}"
# 先建目录再解析绝对路径：否则首次打包时 $OUT 的父目录还不存在，
# `cd` 失败会让 OUT 变成 "/out.zip"，zip 被写到根目录。
mkdir -p "$(dirname "$OUT")"
OUT="$(cd "$(dirname "$OUT")" && pwd)/$(basename "$OUT")"

# ── 打包前先清残留 ──────────────────────────────────────────────
# 自测产物现在写到系统临时目录，但历史残留还在的话顺手清掉。
find "$ROOT" -type d -name build -prune -exec rm -rf {} + 2>/dev/null || true
find "$ROOT" -type d -name __pycache__ -prune -exec rm -rf {} + 2>/dev/null || true
find "$ROOT" -name "*.pyc" -delete 2>/dev/null || true

# .ui-evidence 是门禁运行产物（v3.9 引入）。在包目录里手工跑过
# lint/gate/smoke 就会生成，里面还带着本机时间戳与 git rev。
# 它属于**用户项目**，不属于交付包 —— 打进去等于把开发机的痕迹发给用户。
rm -rf "$ROOT/.ui-evidence" 2>/dev/null || true

cd "$PARENT" || exit 2

rm -f "$OUT"
zip -qr "$OUT" "$NAME" \
  -x "*/build/*" \
     "*/.gradle/*" \
     "*/__pycache__/*" \
     "*/.ui-evidence/*" \
     "*/.bak-v*/" \
     "*.pyc" \
     "*/.idea/*" \
     "*/.git/*" \
     "*.DS_Store"

COUNT=$(unzip -l "$OUT" | tail -1 | awk '{print $2}')
SIZE=$(du -h "$OUT" | cut -f1)

echo "打包完成：$OUT"
echo "  文件数：$COUNT    体积：$SIZE"
echo "  顶层目录：$NAME/"

# ── 自检：包里不该有产物 ────────────────────────────────────────
BAD=$(unzip -l "$OUT" | grep -cE "build/|__pycache__|\.pyc|\.ui-evidence/" || true)
if [ "${BAD:-0}" -gt 0 ]; then
  echo "  ⚠️ 包里混进了 $BAD 个运行产物，请检查"
  exit 1
fi
echo "  ✅ 无运行产物混入"

# ── 自检：顶层目录名必须存在 ────────────────────────────────────
# 注意：不能用 `unzip -l | grep -q`。
# grep -q 找到就提前退出，unzip 收到 SIGPIPE 返回非零，
# 配合 set -o pipefail 会把整个管道判成失败——明明目录在，也报缺失。
LIST="$(unzip -l "$OUT")"
if printf '%s\n' "$LIST" | grep -c "$NAME/" >/dev/null; then
  echo "  ✅ 顶层目录 $NAME/ 存在（unzip && cd 可用）"
else
  echo "  ⚠️ 顶层目录缺失，README 的 unzip && cd 指令会断"
  exit 1
fi
