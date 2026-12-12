#!/usr/bin/env bash
# target-check.sh —— 开工前的靶子检查
#
# 没有靶子的界面，一定是「合规且平庸」：令牌全对、间距全对，
# 但没有任何一处能说出「为什么长这样」。
# 这个脚本把「靶子」变成可检查的事实：DESIGN.md 填了没、
# 参照物写得够不够具体、参考图够不够、色板是不是模板默认值。
#
# 用法：
#   ./scripts/target-check.sh              # 检查当前项目
#   ./scripts/target-check.sh /path/to/app
#
# 退出码：0 通过 / 1 有缺项 / 2 参数错误
#
# 它不判断「方向好不好」——那要人看。它只判断「有没有」。
# 通过 ≠ 好看，只代表「可以开始写第一行代码了」。

set -uo pipefail

ROOT="${1:-.}"
DESIGN="$ROOT/DESIGN.md"
REFDIR="$ROOT/reference"
MIN_REFS=2

fail=0
ok()   { echo "  [ok]   $1"; }
bad()  { echo "  [缺]   $1"; fail=$((fail+1)); }
warn() { echo "  [注意] $1"; }

[ -d "$ROOT" ] || { echo "ERROR: 目录不存在：$ROOT" >&2; exit 2; }

echo "靶子检查：$ROOT"
echo

if [ ! -f "$DESIGN" ]; then
  bad "没有 DESIGN.md —— 先按 android-design-direction 定方向，别写代码"
else
  ok "DESIGN.md 存在"

  # §1 参照物：至少 2 条，每条要长到能写清「借鉴的具体机制」
  n=$(awk '
    /^##[[:space:]]*1([.、 ]|$)/ {on=1; next}
    on && /^##[[:space:]]/ {on=0}
    !on {next}
    /<[^>]*>/ {next}
    /^[[:space:]]*-[[:space:]]/ {if (length($0) > 24) c++; next}
    /^[[:space:]]*\|/ {
      if ($0 ~ /^[[:space:]]*\|[[:space:]]*-/) next
      if ($0 ~ /借鉴点[[:space:]]*\|/) next
      if (length($0) > 40) c++
    }
    END {print c+0}
  ' "$DESIGN")
  if [ "${n:-0}" -ge 2 ]; then
    ok "§1 参照物 $n 条"
  else
    bad "§1 参照物只有 ${n:-0} 条（要 ≥2，每条写清「借鉴了哪个具体机制」）"
  fi

  # 未替换的 <占位符>
  if grep -qE '<[^>]*[一-龥A-Za-z][^>]*>' "$DESIGN"; then
    bad "DESIGN.md 里还有未替换的 <占位符> —— 那不是设计，是模板"
  else
    ok "无未替换占位符"
  fi

  # 模板默认色板：紫 on 黑是最典型的 AI 配色
  if grep -qiE '4F46E5' "$DESIGN" && grep -qE '#000000|#111111' "$DESIGN"; then
    warn "色板仍是模板默认值（#4F46E5 紫 + 黑），这是最典型的 AI 配色"
  else
    ok "色板已自定义"
  fi
fi

# 参考图
if [ ! -d "$REFDIR" ]; then
  bad "没有 reference/ 目录 —— 至少 2 张同类 App 的截图"
else
  cnt=$(find "$REFDIR" -maxdepth 2 -type f \
        \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) \
        | wc -l | tr -d ' ')
  if [ "$cnt" -ge "$MIN_REFS" ]; then
    ok "参考图 $cnt 张"
    [ "$cnt" -lt 3 ] && warn "建议 3 张：一张管布局、一张管密度、一张管细节"
  else
    bad "参考图只有 $cnt 张（要 ≥$MIN_REFS：布局 / 密度各一张起步）"
  fi
fi

# 工程侧：DESIGN.md 说到的样式，代码里得有地方落地
if [ -d "$ROOT/app/src/main/java" ] || [ -d "$ROOT/android/app/src/main/java" ]; then
  ok "找到 Android 源码目录"
else
  warn "没找到 app/src/main/java —— 如果还没建工程，忽略这条"
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "通过。可以开工 —— 但先过一遍 references/decisions.md 的五个决定。"
  exit 0
fi
echo "有 $fail 项没准备好。现在写代码 = 产出「合规但平庸」的界面。"
exit 1
