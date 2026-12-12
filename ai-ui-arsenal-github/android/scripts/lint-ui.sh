#!/usr/bin/env bash
# lint-ui.sh —— 把 SKILL.md 的软约束变成硬检查。AI 会忘记规则，grep 不会。
#
# 用法：
#   ./scripts/lint-ui.sh                          # 自动判断风格，默认扫 app/src/main/java
#   ./scripts/lint-ui.sh path/to/ui --style md3   # 强制按 MD3 规则检查
#   ./scripts/lint-ui.sh . --style m3e
#   ./scripts/lint-ui.sh . --style miuix
#   ./scripts/lint-ui.sh . --style linear   # 近黑画布 + 靛蓝 + 发丝描边 + 零投影
#
# 风格差异（关键）：
#   m3e   —— 禁止手写 tween/easing，必须用 MaterialTheme.motionScheme
#            并且必须有真正的 Expressive 用法（形变 / Emphasized 字阶 / segmented）
#   md3   —— 允许 tween，禁止 Expressive 专有 API
#   miuix —— 禁止 material3 / MaterialTheme；Overlay* 必须在 Miuix Scaffold 内
#   linear —— 零投影、零渐变、圆角只允许 4/6/8/12、字重 510 而非 Bold
# 弄反了会得到一堆假 ERROR，所以先判风格再检查。
#
# --strict-color：把「硬编码色没登记理由」从 WARN 升级为 ERROR。
#   默认只警告，是为了不把存量项目一夜之间打红；新项目建议直接开。
#
# 退出码：0 无 ERROR；1 有 ERROR（可接 pre-commit / CI）；2 参数错误
#
# ── v3.1 修复 ──────────────────────────────────────────────────────────────
# 1. 所有规则统一排除"整行注释"——注释里提到某个 API 不等于用了这个 API。
#    （v3.0 只有 2 条规则排注释，其余会把 "// 这里应该用 Morph(...)" 判成 ERROR）
# 2. 风格自动判定改为扫**整个工程**且大小写不敏感。
#    （v3.0 只扫被检目录，导致 designsystem/ 在目录外时 M3E 项目被判成 md3，
#      整块 Expressive 真实性检查静默不跑，输出"干净"的假绿灯）
# 3. M3E 真实性检查区分"工程级"与"界面级"两个作用域，避免 Token 层与界面层互相污染。

set -uo pipefail

SRC="app/src/main/java"
STYLE="auto"
STRICT_COLOR=0

while [ $# -gt 0 ]; do
  case "$1" in
    --style)   STYLE="${2:-auto}"; shift 2 ;;
    --style=*) STYLE="${1#*=}"; shift ;;
    --strict-color) STRICT_COLOR=1; shift ;;
    -h|--help) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*)        echo "未知参数：$1"; exit 2 ;;
    *)         SRC="$1"; shift ;;
  esac
done

case "$STYLE" in auto|m3e|md3|miuix|linear) ;; *) echo "--style 只能是 auto / m3e / md3 / miuix / linear"; exit 2 ;; esac

if [ ! -d "$SRC" ]; then
  echo "错误：找不到目录 $SRC"
  echo "用法：$0 [源码目录] [--style m3e|md3|miuix|linear]"
  exit 2
fi

# 留痕：跑完往 .ui-evidence/ 写一条，供 audit-claims.sh 核对"你声称跑过"是不是真的
# shellcheck source=_evidence.sh
source "$(dirname "$0")/_evidence.sh" 2>/dev/null || true

# 绝对路径（后面的工程级检查要跨目录找 build 文件，相对路径会找错地方）
SRC="$(cd "$SRC" && pwd)"

# ── v3.9.5：扫到 0 个 .kt 文件时，不许判「干净」 ──────────────────────
# 同一类「空集判真」：门禁要消灭的是**违规代码**，
# 而「0 个文件」=「0 处违规」=「结论：干净」。
# 目录指错、相对路径写错、项目还没建源码，都会得到这个结果。
# 实测：对空目录跑，输出「结论：干净。可以进入截图验收。」exit 0。
KT_COUNT="$(find "$SRC" -name '*.kt' -type f 2>/dev/null | wc -l | tr -d ' ')"
if [ "$KT_COUNT" -eq 0 ]; then
  echo "ERROR: $SRC 下没有任何 .kt 文件" >&2
  echo "  这不是「干净」，是没扫到东西。" >&2
  echo "  默认路径是 app/src/main/java；单模块工程直接传 ." >&2
  exit 2
fi

# 工程根：往上找 settings.gradle / settings.gradle.kts
PROJECT_ROOT="$SRC"
IS_PROJECT=0
_d="$SRC"
for _i in 1 2 3 4 5 6; do
  if [ -f "$_d/settings.gradle" ] || [ -f "$_d/settings.gradle.kts" ]; then
    PROJECT_ROOT="$_d"; IS_PROJECT=1; break
  fi
  _d="$(dirname "$_d")"
  [ "$_d" = "/" ] && break
done

ERRORS=0
WARNS=0

hit() {           # hit 级别 标签 说明 grep结果
  local level="$1" tag="$2" desc="$3" out="$4"
  [ -z "$out" ] && return 0
  local n
  n=$(printf '%s\n' "$out" | wc -l | tr -d ' ')
  if [ "$level" = "ERROR" ]; then ERRORS=$((ERRORS + n)); else WARNS=$((WARNS + n)); fi
  printf '\n\033[1m%s [%s]\033[0m %s  (%s 处)\n' "$level" "$tag" "$desc" "$n"
  printf '%s\n' "$out" | head -20 | sed 's/^/    /'
  [ "$n" -gt 20 ] && echo "    ... 另有 $((n - 20)) 处"
  return 0
}

# ── 注释行过滤 ───────────────────────────────────────────────────────────
# 整行都是注释的行不算"用了这个 API"。
# 多文件输出格式 "path:line:content"，单文件输出格式 "line:content"。
RE_COMMENT_MULTI='^[^:]+:[0-9]+:[[:space:]]*(//|\*|/\*)'
RE_COMMENT_SINGLE='^[0-9]+:[[:space:]]*(//|\*|/\*)'

# scan_at <目录> <正则> [排除正则] [大小写不敏感]
# 输出：命中行（已剔除整行注释、已剔除 lint-ignore 行）
#
# v3.7 修复：必须排除点目录（.skills / .agent / .claude / .git …）。
# install.sh --project 会把技能包装到项目根的 .skills/，里面有 m3e-ui / md3-ui /
# miuix-ui 三套 golden-screen.kt。工程级检查（风格判定、MD3 混搭、M3E 真实性）
# 扫的是整个工程，于是：
#   · MD3 项目被 .skills/m3e-ui 的参考代码判成"混入 Expressive"；
#   · Miuix 项目被 .skills/md3-ui 判成"混入 material3"；
#   · M3E 项目的 has_project 被参考代码喂饱 → 真实缺失被掩盖（假绿灯）。
# 技能包不是项目源码，一律不参与静态检查。
GREP_EXCLUDES=(--exclude-dir=build --exclude-dir=.gradle --exclude-dir=.idea --exclude-dir='.*')

scan_at() {
  local dir="$1" pat="$2" excl="${3:-}" icase="${4:-}"
  local out
  if [ "$icase" = "icase" ]; then
    out=$(grep -rniE "$pat" "$dir" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null || true)
  else
    out=$(grep -rnE "$pat" "$dir" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null || true)
  fi
  out=$(printf '%s\n' "$out" | grep -vE "$RE_COMMENT_MULTI" | grep -v 'lint-ignore' | sed '/^$/d')
  if [ -n "$excl" ] && [ -n "$out" ]; then
    out=$(printf '%s\n' "$out" | grep -vE "$excl" || true)
  fi
  printf '%s\n' "$out"
}

# 扫被检目录（界面代码）
scan() {          # scan 正则 [排除正则]
  scan_at "$SRC" "$1" "${2:-}"
}

# 扫整个工程（项目级事实：主题接入、依赖、风格判定）
scan_project() {  # scan_project 正则 [排除正则] [icase]
  scan_at "$PROJECT_ROOT" "$1" "${2:-}" "${3:-}"
}

# 扫被检目录里的"界面代码"——排除 designsystem/ 与 Token 定义的行。
# 用途：判断"这个特性有没有真的被界面用上"（而不是只被 Token 层声明）。
scan_ui() {       # scan_ui 正则 [排除正则]
  local out
  out=$(scan "$1" "${2:-}")
  printf '%s\n' "$out" | grep -vE 'designsystem/|M3E\.|Md3\.|/R\.java' | sed '/^$/d'
}

# 行级判定：某行含 patternA，但同一行既不含 okA 也不含 okB → 违规
# 用于"同一个标识符有两种合法用法"的情况（如 MaterialShapes.X 可以喂 Morph，也可以当 Shape）
line_bad() {       # line_bad 违规正则 合法正则A 合法正则B
  local pat="$1" okA="$2" okB="$3"
  scan_at "$SRC" "$pat" | grep -vE "$okA" | grep -vE "$okB" | sed '/^$/d'
}

# 文件级判定：文件里用了 pattern，但整个文件没有 import 那条 → 编译不过
file_missing_import() {   # file_missing_import 使用正则 import正则
  local use="$1" imp="$2"
  local f hits
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    hits="$(grep -nE "$use" "$f" 2>/dev/null \
            | grep -vE "$RE_COMMENT_SINGLE" | grep -v 'lint-ignore' | sed '/^$/d' || true)"
    [ -z "$hits" ] && continue
    if ! grep -qE "$imp" "$f" 2>/dev/null; then
      printf '%s\n' "$hits" | sed "s|^|MISSING-IMPORT |"
    fi
  done < <(grep -rlE "$use" "$SRC" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null)
}

# 文件级判定：文件里用了 pattern，但整个文件没有 required → 提示
# 只输出每个文件的第一处命中，避免同一文件里 10 个 Icon 把计数刷爆。
file_without() {   # file_without 使用正则 必需正则
  local use="$1" req="$2"
  local f hits
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    hits="$(grep -nE "$use" "$f" 2>/dev/null \
            | grep -vE "$RE_COMMENT_SINGLE" | grep -v 'lint-ignore' | sed '/^$/d' || true)"
    [ -z "$hits" ] && continue
    if ! grep -qE "$req" "$f" 2>/dev/null; then
      printf '%s\n' "$hits" | head -1 | sed "s|^|$f:|"
    fi
  done < <(grep -rlE "$use" "$SRC" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null)
}

# has 系列
has() {           # has 正则（被检目录）
  [ -n "$(scan "$1")" ]
}
has_ui() {        # has_ui 正则（界面代码，不含 Token 层）
  [ -n "$(scan_ui "$1")" ]
}
has_project() {   # has_project 正则 [排除正则] [icase]（整个工程）
  [ -n "$(scan_project "$@")" ]
}

# Token 层白名单：只有这几个前缀允许出现字面量
TOKEN_EXCL='designsystem/|M3E\.|Md3\.'
# 纯 Token 文件路径（这些文件里出现 dp/sp/色值是正常的）
TOKEN_PATH_EXCL='designsystem/'

# ── v3.2 修复：TOKEN_PATH_EXCL 之前声明了却从来没被用上 ─────────────
# 后果：用户的 `ui/designsystem/Tokens.kt` 会被判
#   "dp 字面量，应改用 Token" / "硬编码颜色，应改用 colorScheme"
# 而这个文件存在的意义**就是**定义这些字面量——
# 这是自相矛盾的指导，AI 真照着改会把自己的 Token 文件掏空。
#
# 修法：字面量类规则一律排除 designsystem/ 路径。
# 注意 scan_at 输出的是 `路径:行号:内容`，路径就在行首，
# 所以同一个 grep -vE 就能按路径过滤。
LITERAL_EXCL="$TOKEN_PATH_EXCL|$TOKEN_EXCL"

# ---------- 风格判定 ----------
if [ "$STYLE" = "auto" ]; then
  # 注意：material3 没有 MaterialExpressiveTheme 这个 API，
  # 判定依据只能用真实存在的 MotionScheme / MaterialShapes / segmentedShapes。
  #
  # v3.1 修复：扫**整个工程**且大小写不敏感。
  #  - 扫工程：designsystem/ 常常在 app/src/main/java 之外，
  #    只扫被检目录会把 M3E 项目判成 md3 → Expressive 检查整块不跑（假绿灯）。
  #  - 不区分大小写：官方写法是 motionScheme（参数名）与 MotionScheme（类名）两种。
  #  - 不排除 designsystem/：主题层出现 MotionScheme 恰恰是最强的 M3E 信号。
  if has_project 'top\.yukonga\.miuix' '' icase; then
    STYLE="miuix"
  elif has_project 'MotionScheme|MaterialShapes|segmentedShapes' '' icase; then
    STYLE="m3e"
  else
    STYLE="md3"
  fi
  DETECTED="（自动判定）"
else
  DETECTED="（手动指定）"
fi

echo "扫描目录：$SRC"
echo "风格层：$STYLE $DETECTED"
echo "════════════════════════════════════════════════════════"

# ---------- 通用 ERROR ----------

hit ERROR "M2" "引用了已废弃的 Material 2（androidx.compose.material.*）" \
  "$(scan 'androidx\.compose\.material\.' 'material3|material\.icons')"

hit ERROR "API" "expressiveDarkColorScheme 不存在，Expressive 调色板只有 light" \
  "$(scan 'expressiveDarkColorScheme')"

hit ERROR "API" "material3 没有 MaterialExpressiveTheme，传 motionScheme 的 MaterialTheme 重载才是官方入口" \
  "$(scan 'MaterialExpressiveTheme')"

hit ERROR "API" "MaterialShapes.X 是 RoundedPolygon，当 Shape 用必须 .toShape()（否则编译不过）" \
  "$(line_bad 'MaterialShapes\.[A-Za-z0-9]+' '\.toShape' 'Morph\(')"

# v3.9.4 修复：旧规则 `fontSize\s*=` 会把
#   fontSize = MaterialTheme.typography.bodyLarge.fontSize
# 这种**合法的 token 引用**判成 ERROR，逼人加 lint-ignore。
# 只抓字面量：fontSize = 18.sp / fontSize = 18.5.sp
hit ERROR "TYPE" "fontSize 字面量，应改用 MaterialTheme.typography" \
  "$(scan 'fontSize\s*=\s*[0-9]+(\.[0-9]+)?\s*\.\s*sp' "$TOKEN_EXCL")"

# ---------- 通用 A11Y ----------

hit ERROR "A11Y" "contentDescription 是空字符串——装饰图标传 null，可读图标写真实文案" \
  "$(scan 'contentDescription\s*=\s*""')"

hit WARN "A11Y" "文件用了 Icon/Image 但整个文件没有 contentDescription（读屏读不出来）" \
  "$(file_without '\b(Icon|Image)\(' 'contentDescription')"

# ---------- 按风格差异判定 ----------

if [ "$STYLE" = "m3e" ]; then
  hit ERROR "MOTION" "M3E 禁止手写 tween/easing，必须用 MaterialTheme.motionScheme 或人格弹簧" \
    "$(scan '\btween(<[^>()]+>)?[[:space:]]*\(' "$TOKEN_EXCL")"

  hit ERROR "MOTION" "手写 FastOutSlowIn / LinearEasing 曲线" \
    "$(scan 'FastOutSlowInEasing|LinearEasing|EaseInOut' "$TOKEN_EXCL")"

  hit ERROR "MOTION" "手写 durationMillis，应改用 personality.motion.short()/medium()/long()" \
    "$(scan 'durationMillis\s*=' "$TOKEN_EXCL")"

  hit WARN "MOTION" "无限循环动效（rememberInfiniteTransition / infiniteRepeatable）——装饰性无限动画一律砍掉，加载态用官方组件" \
    "$(scan 'rememberInfiniteTransition|infiniteRepeatable' "$TOKEN_EXCL")"

  # 只判**单行调用**：多行调用里 spec 通常在下一行，按行判会误报。
  hit WARN "MOTION" "单行 animate*AsState 没传 animationSpec（默认弹簧不归人格管）" \
    "$(scan 'animate[A-Za-z]+AsState[^(]*\([^)]*\)' "$TOKEN_EXCL" | grep -v 'animationSpec' || true)"

  hit ERROR "MORPH" "用了 Morph 但没 import androidx.graphics.shapes.Morph（编译不过）" \
    "$(file_missing_import '\bMorph\(' 'androidx\.graphics\.shapes\.Morph')"

  # 工程级：整个项目有没有引 graphics-shapes 依赖。
  # 只有确实找到了 gradle 工程根才判——扫一个孤立的参考目录时，
  # 找不到 gradle 文件不代表依赖缺失，报 ERROR 是误伤。
  if [ "$IS_PROJECT" = "1" ] && [ -n "$(scan 'Morph\(')" ]; then
    if ! grep -rn 'graphics-shapes' "$PROJECT_ROOT" --include='*.gradle' --include='*.gradle.kts' \
         --include='*.toml' --exclude-dir=build --exclude-dir=.gradle 2>/dev/null | grep -q .; then
      echo ""
      echo -e "\033[1mERROR [MORPH]\033[0m 用了 Morph 但工程里找不到 androidx.graphics:graphics-shapes 依赖（编译不过）"
      ERRORS=$((ERRORS + 1))
    fi
  fi

  # ---- M3E 真实性检查：声明了 Expressive 就要有真用法 ----
  # 作用域约定：
  #   has_project —— 工程级事实（主题接没接 MotionScheme、Token 层有没有弹簧参数）
  #   has_ui      —— 界面级事实（界面里有没有真的用到具名形状 / 形变 / 强调字阶）
  # v3.0 用同一个 scan 扫被检目录，导致 designsystem/ 在目录外时全部误报。

  if ! has_project 'MaterialShapes\.[A-Za-z0-9]+'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 工程里没有任何 MaterialShapes 具名形状——形状没有表达力"
    WARNS=$((WARNS + 1))
  fi

  if ! has_ui 'Morph\(|MorphShape'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 界面里没有任何 Morph 形变——只有形状没有过程"
    WARNS=$((WARNS + 1))
  fi

  if ! has_ui 'Emphasized'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 界面里没有用到任何 Emphasized 字阶——少了一半表达力"
    echo "    （Expressive 的层级靠字重，不靠字号。displayLargeEmphasized / titleMediumEmphasized 等 15 个）"
    WARNS=$((WARNS + 1))
  fi

  if ! has_ui 'segmentedShapes|segmentedColors'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 界面里没用 segmented 列表——M3E 列表的首尾大圆角 + 细缝几何没体现"
    WARNS=$((WARNS + 1))
  fi

  if has_ui 'MaterialShapes\.' && ! has_ui 'indication\s*=\s*null'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 用了形变但没关掉涟漪（indication = null）——两种反馈叠加会显脏"
    WARNS=$((WARNS + 1))
  fi

  if ! has_ui 'HapticFeedbackType|performHapticFeedback'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 界面里没有任何触感反馈（performHapticFeedback）——手机上会显得'没回应'"
    WARNS=$((WARNS + 1))
  fi

  # motionScheme 通常在 ui/designsystem/ 里，不在被检目录——所以扫整个工程。
  if ! has_project 'MotionScheme\.expressive\(\)|motionScheme\s*='; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 没看到 motionScheme 接入——动效没走 Expressive 弹簧"
    WARNS=$((WARNS + 1))
  fi

  # 弹簧参数住在 Personality.kt 里；界面侧只要引用了人格弹簧就算接上了。
  if ! has_project 'dampingRatio|stiffness|springSpec\(|personality\.motion'; then
    echo ""
    echo -e "\033[1mWARN [M3E]\033[0m 没有任何弹簧参数（dampingRatio / stiffness）——动效是套的，不是设计的"
    WARNS=$((WARNS + 1))
  fi
elif [ "$STYLE" = "miuix" ]; then
  # Miuix 是第三套风格层：不是 Material 的换皮，禁止混用。
  hit ERROR "STYLE" "Miuix 项目混入 material3（两套风格层不能共存，迁移期请按屏隔离）" \
    "$(scan_project 'androidx\.compose\.material3\.')"

  hit ERROR "STYLE" "Miuix 项目使用 MaterialTheme（应使用 MiuixTheme）" \
    "$(scan '\bMaterialTheme\b')"

  hit WARN "OVERLAY" "OverlayDialog/OverlayBottomSheet 必须在 Miuix Scaffold 内，否则弹层不显示" \
    "$(file_without 'OverlayDialog\(|OverlayBottomSheet\(' 'Scaffold\(')"

  if ! has_project 'MiuixTheme\s*\('; then
    echo ""
    echo -e "\033[1mWARN [MIUIX]\033[0m 工程里没看到 MiuixTheme 包裹——组件拿不到 Miuix 主题"
    WARNS=$((WARNS + 1))
  fi

  if [ "$IS_PROJECT" = "1" ] && [ -n "$(scan 'MiuixIcons\.')" ]; then
    if ! grep -rn 'miuix-icons' "$PROJECT_ROOT" --include='*.gradle' --include='*.gradle.kts' \
         --include='*.toml' --exclude-dir=build --exclude-dir=.gradle 2>/dev/null | grep -q .; then
      echo ""
      echo -e "\033[1mWARN [MIUIX]\033[0m 用了 MiuixIcons 但工程里找不到 miuix-icons 依赖（扩展图标可能编译不过）"
      WARNS=$((WARNS + 1))
    fi
  fi

  # 模糊：Miuix 允许用，但必须有 miuix-blur，且 Android minSdk >= 33
  if [ "$IS_PROJECT" = "1" ]; then
    if [ -n "$(scan '\.blur\(|RenderEffect\.createBlurEffect')" ]; then
      if ! grep -rn 'miuix-blur' "$PROJECT_ROOT" --include='*.gradle' --include='*.gradle.kts' \
           --include='*.toml' --exclude-dir=build --exclude-dir=.gradle 2>/dev/null | grep -q .; then
        echo ""
        echo -e "\033[1mWARN [MIUIX]\033[0m 用了模糊效果但工程里找不到 miuix-blur 依赖"
        WARNS=$((WARNS + 1))
      fi
    fi
    if grep -rn 'miuix-blur' "$PROJECT_ROOT" --include='*.gradle' --include='*.gradle.kts' \
         --include='*.toml' --exclude-dir=build --exclude-dir=.gradle 2>/dev/null | grep -q .; then
      minsdk="$(grep -rhoE 'minSdk(Version)?[[:space:]]*[=:]?[[:space:]]*[0-9]+' "$PROJECT_ROOT" \
        --include='*.gradle' --include='*.gradle.kts' --exclude-dir=build --exclude-dir=.gradle 2>/dev/null \
        | grep -oE '[0-9]+$' | sort -n | head -1)"
      if [ -n "$minsdk" ] && [ "$minsdk" -lt 33 ]; then
        echo ""
        echo -e "\033[1mWARN [MIUIX]\033[0m 用了 miuix-blur，但工程 minSdk=$minsdk < 33（Android 模糊能力不足，需降级）"
        WARNS=$((WARNS + 1))
      fi
    fi
  fi
elif [ "$STYLE" = "md3" ]; then
  # MD3 项目混入 Expressive 专有 API —— 扫全工程，
  # 因为 designsystem/ 里用了 MaterialShapes 同样算冲突（Token 层不能偷偷引入 M3E）。
  hit ERROR "STYLE" "MD3 项目混入 Expressive 专有 API（若已升级，用 --style m3e）" \
    "$(scan_project 'MotionScheme|MaterialShapes|segmentedShapes|SplitButton|ButtonGroup|FloatingToolbar|ContainedLoadingIndicator|WavyLinearProgressIndicator|ShortNavigationBar|expressiveLightColorScheme|expressiveDarkColorScheme|[A-Za-z]+Emphasized|top\.yukonga\.miuix|\.toShape\(' 'Md3\.')"
elif [ "$STYLE" = "linear" ]; then
  # Linear 层：深度靠「表面阶梯 + 发丝描边」，不靠阴影。
  # 下面四条不是审美偏好，是这套风格的**证伪条件**——
  # 出现任意一条，这一屏就不是 Linear，而是「深色的 MD3」。

  hit ERROR "ELEV" "Linear 层禁止 elevation / 投影：深度只能用 #08090A → #0F1011 → #191A1B 的亮度阶梯" \
    "$(scan 'shadowElevation\s*=\s*[1-9]|tonalElevation\s*=\s*[1-9]|Modifier\.shadow\(' "$TOKEN_EXCL")"

  hit ERROR "GRADIENT" "Linear 层禁止渐变（产品界面零渐变；渐变只属于官网营销页）" \
    "$(scan 'Brush\.(linear|radial|vertical|horizontal|sweep)Gradient' "$LITERAL_EXCL")"

  # 圆角只允许 4 / 6 / 8 / 12：先粗扫，再用 awk 剔掉合法值，
  # 这样 24.dp / 16.dp 会留下，8.dp 不会误报。
  hit ERROR "RADIUS" "Linear 层圆角只允许 4 / 6 / 8 / 12 dp（大圆角会立刻变回 MD3 观感）" \
    "$(scan 'RoundedCornerShape\s*\(\s*[0-9]+(\.[0-9]+)?\s*\.dp' "$LITERAL_EXCL" \
        | awk '{
            if (match($0, /RoundedCornerShape\([ ]*[0-9]+(\.[0-9]+)?[ ]*\.dp/)) {
              seg = substr($0, RSTART, RLENGTH); gsub(/ /, "", seg)
              if (seg ~ /^RoundedCornerShape\((4|6|8|12)\.dp$/) next
            }
            print
          }')"

  hit WARN "WEIGHT" "Linear 的强调字重是 510/520，不是 Bold——加粗会让信息密度塌掉" \
    "$(scan 'fontWeight\s*=\s*FontWeight\.(Bold|Black|ExtraBold)' "$TOKEN_EXCL")"

  hit WARN "ACCENT" "强调色 #5E6AD2 只给交互，占比应 <3%：容器请用表面阶梯色，不要整块铺靛蓝" \
    "$(scan 'containerColor\s*=\s*Color\(0xFF5E6AD2\)' "$LITERAL_EXCL")"
fi

# ---------- WARN：可疑，建议人工复核 ----------

hit WARN "DP" "dp 字面量，应改用 Token" \
  "$(scan '[0-9]+(\.[0-9]+)?\.dp' "$LITERAL_EXCL")"

hit WARN "SP" "sp 字面量，应改用 Theme 字阶" \
  "$(scan '[0-9]+(\.[0-9]+)?\.sp' "$LITERAL_EXCL")"

hit WARN "COLOR" "硬编码颜色，应改用 colorScheme / semanticColors()" \
  "$(scan 'Color\(0x' "$LITERAL_EXCL")"

hit WARN "COLOR" "Color.White/Black/Gray 在深色模式会翻车，应改用 colorScheme" \
  "$(scan 'Color\.(White|Black|Gray)' "$LITERAL_EXCL")"

# ---------- 色彩预算：彩色要能说出为什么（v3.9.7） ----------
# 这条判据的来源是 ui-moments 的一条纪律：整个图鉴 36 个原创控件默认单色，
# 只有 Color 那一页允许彩色，理由是「这几个控件没有颜色就不成立」
# （色轮、拉绳灯、硬币正反面）。它靠人守，我们把它变成可核对的账。
#
# 为什么不能只靠上面那条 WARN：
#   "硬编码颜色，应改用 colorScheme" 是个**无条件**建议，AI 的应对方式是
#   把颜色挪进 designsystem/（那里被排除），于是检查通过、彩色照旧。
#   真正该问的不是「你有没有用字面量」，而是「这个颜色为什么非有不可」。
#
# 机制：DESIGN.md 里写一节 ## 色彩预算，每行一个色值 + 用途 + 理由。
#   源码里出现 Color(0x...) 但表里没有 → 这笔彩色没有举证。
#   找不到 DESIGN.md 就不报（缺 DESIGN.md 是另一条问题，不在这里重复罚）。
DESIGN_MD=""
for _cand in "$PROJECT_ROOT/DESIGN.md" "$PROJECT_ROOT/design/DESIGN.md"; do
  [ -f "$_cand" ] && { DESIGN_MD="$_cand"; break; }
done

HARD_COLORS="$(scan 'Color\(0x[0-9A-Fa-f]{6,8}\)' "$LITERAL_EXCL")"

if [ -n "$DESIGN_MD" ]; then
  if grep -qE '^##[[:space:]]*色彩预算' "$DESIGN_MD"; then
    # 表里的色值：允许带 # 或不带，6 位或 8 位（8 位取后 6 位）
    BUDGET="$(awk '
      /^##[[:space:]]*色彩预算/ { on = 1; next }
      on && /^##[[:space:]]/    { on = 0 }
      on                        { print }
    ' "$DESIGN_MD" | grep -oE '#[0-9A-Fa-f]{6,8}' | sed 's/^#//' \
      | tr 'a-f' 'A-F' | awk '{ if (length($0) == 8) print substr($0, 3); else print }' \
      | sort -u)"

    if [ -n "$HARD_COLORS" ]; then
      UNDECLARED=""
      while IFS= read -r _ln; do
        [ -z "$_ln" ] && continue
        _hex="$(printf '%s\n' "$_ln" | grep -oE 'Color\(0x[0-9A-Fa-f]{6,8}\)' | head -1 \
                | sed -E 's/Color\(0x//; s/\)$//' | tr 'a-f' 'A-F')"
        case "${#_hex}" in 8) _hex="${_hex:2}" ;; esac
        if ! printf '%s\n' "$BUDGET" | grep -qx "$_hex"; then
          UNDECLARED="${UNDECLARED}${_ln}"$'\n'
        fi
      done <<< "$HARD_COLORS"
      UNDECLARED="$(printf '%s' "$UNDECLARED" | sed '/^$/d')"
      if [ -n "$UNDECLARED" ]; then
        if [ "$STRICT_COLOR" -eq 1 ]; then
          hit ERROR "COLOR-BUDGET" "彩色没有登记理由：在 DESIGN.md 的「色彩预算」表里补一行（色值 / 用途 / 为什么非它不可），或改回 colorScheme" "$UNDECLARED"
        else
          hit WARN "COLOR-BUDGET" "彩色没有登记理由：在 DESIGN.md 的「色彩预算」表里补一行（色值 / 用途 / 为什么非它不可），或改回 colorScheme" "$UNDECLARED"
        fi
      fi
    fi
  elif [ -n "$HARD_COLORS" ]; then
    hit WARN "COLOR-BUDGET" "有硬编码彩色，但 DESIGN.md 没有「## 色彩预算」节——这些颜色目前没有理由" \
      "$(printf '%s\n' "$HARD_COLORS" | head -1)"
  fi
fi

if [ "$STYLE" != "linear" ]; then
  hit WARN "ELEV" "Modifier.shadow，应用 Surface(tonalElevation = ...)" \
    "$(scan 'Modifier\.shadow\(' "$TOKEN_EXCL|FloatingActionButton")"
fi

hit WARN "DIVIDER" "HorizontalDivider 可能过多（一屏 >3 条说明结构没做出来）" \
  "$(scan 'HorizontalDivider\(')"

hit WARN "SPACER" "Spacer 撑布局，应用 Arrangement.spacedBy / contentPadding" \
  "$(scan 'Spacer\(Modifier\.(height|width)\(')"

hit WARN "CENTER" "Column 居中，页面主体应左对齐到 screenH" \
  "$(scan 'horizontalAlignment\s*=\s*Alignment\.CenterHorizontally')"

hit WARN "SHAPE" "所有容器圆角写死同一个值——形状要按容器类型分层（卡片/对话框/输入框不同）" \
  "$(scan 'RoundedCornerShape\([0-9]+\.dp\)' "$LITERAL_EXCL")"

# 以下两条来自"禁学清单"的可判定部分。
# 它们的共同点：不是"我觉得丑"，而是"这一屏可以数出来"。

if [ "$STYLE" != "linear" ]; then
  hit WARN "GRADIENT" "渐变（按钮/卡片/背景）——工具类界面用渐变=廉价感，直接用 colorScheme 的角色色" \
    "$(scan 'Brush\.(linear|radial|vertical|horizontal|sweep)Gradient' "$LITERAL_EXCL")"
fi

# Miuix 有 miuix-blur 模块，模糊是官方能力；不要在 Miuix 层一刀切禁掉。
if [ "$STYLE" != "miuix" ]; then
  hit WARN "BLUR" "模糊/毛玻璃——Android 上性能差、边缘发脏，工具类界面用 surfaceContainer 层级代替" \
    "$(scan '\.blur\(|RenderEffect\.createBlurEffect' "$LITERAL_EXCL")"
fi

# ---------- 装饰预算：够用就好（v3.9.9） ----------
#
# 前面这些规则查的是「用错了 API」。下面两条查的是**用得太多**——
# ui-patterns §9 的减法清单里，唯一能机械判定的两类：
#
#   EMOJI  emoji 当图标：字形跨平台不一致、不能着色，
#          且没有 emoji 字形的系统（Linux / 定制 ROM / 旧 WebView）
#          直接渲染成豆腐块 □。本包实测踩到过。
#   DECOR 装饰密度：一个文件里同时出现渐变 + 阴影 + 模糊 + 彩色 badge，
#          每一项单独看都合法，叠在一起就是「做得多」。
#
# 关键：这两条都是 WARN，不是 ERROR。
# 「多」不是错误——大促页就该热闹。规则的作用是**逼你说出理由**，
# 不是拦住你。

# emoji 检测：Unicode 表情符号主要落在三个区段
EMOJI_RE='[\x{1F300}-\x{1FAFF}\x{1F000}-\x{1F2FF}\x{2600}-\x{27BF}\x{FE0F}]'
if grep -rqnP "$EMOJI_RE" "$SRC" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null; then
  hit WARN "EMOJI" "emoji 当图标——字形跨平台不一致、不能着色、无 emoji 字形的系统会变豆腐块 □；用 Material 图标或纯文字" \
    "$(grep -rnP "$EMOJI_RE" "$SRC" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null \
      | grep -vE "$RE_COMMENT_MULTI" | grep -v 'lint-ignore' | sed '/^$/d' | head -20)"
fi

# 装饰密度：单个文件里同时出现 3 类及以上装饰 API
DECOR_PATTERNS='Brush\.(linear|radial|vertical|horizontal|sweep)Gradient|Modifier\.shadow\(|\.blur\(|RenderEffect\.createBlurEffect'
DECOR_FILES=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  n=$(grep -nE "$DECOR_PATTERNS" "$f" 2>/dev/null \
        | grep -vE "$RE_COMMENT_SINGLE" | grep -v 'lint-ignore' | sed '/^$/d' | wc -l | tr -d ' ')
  if [ "${n:-0}" -ge 3 ]; then
    DECOR_FILES="${DECOR_FILES}${f}
"
  fi
done < <(find "$SRC" -name '*.kt' -type f 2>/dev/null | grep -vE '/(build|\.gradle|\.idea|\.)')

if [ -n "$DECOR_FILES" ]; then
  hit WARN "DECOR" "装饰密度偏高（同一文件 ≥3 处装饰 API）——每处单独看都合法，叠起来就是「做得多」。逐个问：删掉它，用户完成任务的路径变了吗？" \
    "$(printf '%s' "$DECOR_FILES" | sed '/^$/d' | head -20)"
fi

# ---------- 动作反馈（ui-patterns §6.5） ----------
#
# 实测踩到过的坑（WorkBuddy 签到工具，v3.6 + 「Linear 风格」提示词生成）：
#   按钮转圈动画有，数字也变了，但**全程没有任何成功/失败提示**。
#   录屏逐帧差分：点完后 14.6 秒完全静止，spinner / Toast / 数字变化一个都没有。
#   结论：动画 ≠ 反馈。「有结果」这一段最常被漏掉。
#
# 下面两条能机检「漏反馈」的最常见形态，同样都是 WARN。

# NOFEEDBACK：有可点击的按钮，却没有结果提示组件（Snackbar / Toast / Dialog）
#
# 判据按**文件**算：项目里别处有 Snackbar 不算数——
# 点了这一下没有提示，就是这一下没有提示。
# 全项目都没有提示组件时也算（此时所有带 onClick 的文件都会被列出）。
FEEDBACK_HINTS='showSnackbar|SnackbarHost|Toast\.makeText|Snackbar\(|showToast|AlertDialog|BasicAlertDialog'

CLICK_FILES=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  n=$(grep -nE 'onClick[[:space:]]*=' "$f" 2>/dev/null \
        | grep -vE "$RE_COMMENT_SINGLE" | grep -v 'lint-ignore' | sed '/^$/d' | wc -l | tr -d ' ')
  if [ "${n:-0}" -ge 1 ]; then
    CLICK_FILES="${CLICK_FILES}${f}
"
  fi
done < <(find "$SRC" -name '*.kt' -type f 2>/dev/null | grep -vE '/(build|\.gradle|\.idea|\.)')

PROJECT_HAS_FEEDBACK=0
if grep -rqnE "$FEEDBACK_HINTS" "$SRC" --include='*.kt' "${GREP_EXCLUDES[@]}" 2>/dev/null; then
  PROJECT_HAS_FEEDBACK=1
fi

NOBACK_FILES=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if ! grep -qnE "$FEEDBACK_HINTS" "$f" 2>/dev/null; then
    NOBACK_FILES="${NOBACK_FILES}${f}
"
  fi
done < <(printf '%s' "$CLICK_FILES" | sed '/^$/d')

if [ -n "$NOBACK_FILES" ]; then
  if [ "$PROJECT_HAS_FEEDBACK" -eq 0 ]; then
    hit WARN "NOFEEDBACK" "有 onClick 却没有结果提示（无 Snackbar / Toast / Dialog）——用户点了不知道成没成，静默失败最糟。补一段「有结果」（§6.5）" \
      "$(printf '%s' "$NOBACK_FILES" | sed '/^$/d' | head -20)"
  else
    hit WARN "NOFEEDBACK" "这个文件有 onClick 但没有结果提示（项目里别处有 Snackbar）——点到这里的动作没有回音。确认是不是漏了这个操作" \
      "$(printf '%s' "$NOBACK_FILES" | sed '/^$/d' | head -20)"
  fi
fi

# NOSTATE：有 onClick 的文件里找不到任何加载/进行中状态字段，
#         说明按钮点了之后既不转圈也不置灰——用户会连点
STATE_HINTS='isLoading|isRefreshing|isSubmitting|isPending|isBusy|isProcessing|isSyncing|isFetching|loading|refreshing|submitting|pending|syncing|fetching|inFlight|enabled[[:space:]]*=[[:space:]]*!|!.*enabled|CircularProgressIndicator|LinearProgressIndicator|AnimatedVisibility|BootstrapProgress'
STATE_FILES=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if ! grep -qnE "$STATE_HINTS" "$f" 2>/dev/null; then
    STATE_FILES="${STATE_FILES}${f}
"
  fi
done < <(printf '%s' "$CLICK_FILES" | sed '/^$/d')

if [ -n "$STATE_FILES" ]; then
  hit WARN "NOSTATE" "有 onClick 但找不到加载状态字段（isLoading / isRefreshing / pending…）——按钮点了没反应，用户会连点发多次请求。给操作加独立的进行中状态" \
    "$(printf '%s' "$STATE_FILES" | sed '/^$/d' | head -20)"
fi

# ---------- 无源元素（ui-patterns §10） ----------
#
# 实测踩到的坑（WorkBuddy 签到工具）：首页凭空多了一行日期。
# 后端 API 只能捕捉「今天签没签到」，那行日期谁也不需要——
# 它不是设计出来的，是模型按训练语料里的统计常态补出来的。
#
# 社区给这类东西起了名字：
#   fake chrome      —— nobody asked for 的元数据（时间戳、版本号、LIVE）
#   best practice trap —— 按互联网惯例加，后端根本没这功能
#
# 两条都是 WARN：无源元素不是编译错误，是**需要你说出理由**的东西。
# 豁免：// ui-allow: NOORIGIN <理由>  或  // lint-ignore

# 界面渲染的标志——只有出现在界面层的取时间才可能是"自己造的时间"。
# 数据层/仓库层取时间是对的（那是它该干的事）。
UI_RENDER_HINTS='@Composable|Text\(|TextView|setContent|inflate|Modifier\.|Column\(|Row\(|Box\(|Scaffold\(|LazyColumn\(|LazyRow\(|Card\(|Surface\('

# NOORIGIN：界面层自己取当前时间
LOCAL_NOW_RE='LocalDate\.now\(\)|LocalDateTime\.now\(\)|Instant\.now\(\)|ZonedDateTime\.now\(\)|OffsetDateTime\.now\(\)|System\.currentTimeMillis\(\)|Calendar\.getInstance\(\)|Date\(\)'
NOORIGIN_OUT=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  # 必须是界面文件
  grep -qE "$UI_RENDER_HINTS" "$f" 2>/dev/null || continue
  # 必须真的取了本地时间，且那行没豁免
  m=$(grep -nE "$LOCAL_NOW_RE" "$f" 2>/dev/null \
        | grep -vE "$RE_COMMENT_SINGLE" | grep -v 'lint-ignore' | grep -v 'ui-allow' | sed '/^$/d' || true)
  [ -n "$m" ] && NOORIGIN_OUT="${NOORIGIN_OUT}$(printf '%s\n' "$m" | sed "s|^|$f:|")
"
done < <(find "$SRC" -name '*.kt' -type f 2>/dev/null | grep -vE '/(build|\.gradle|\.idea|\.)')

if [ -n "$NOORIGIN_OUT" ]; then
  hit WARN "NOORIGIN" "界面层自己取当前时间（LocalDate.now() / System.currentTimeMillis() / Date()…）——这个日期/时间是界面造的，不是后端给的。按 §10 三问：它有源吗？没有就删，或改成后端字段" \
    "$(printf '%s' "$NOORIGIN_OUT" | sed '/^$/d' | head -20)"
fi

# FAKEDATA：硬编码的伪状态 / 伪统计字面量
#
# 只抓**明显是编的**形态：写死的日期、版本号、百分比、量级、LIVE 角标。
# 不抓普通数字（行号、步数、正常文案里的数）。
FAKEDATA_RE='"[^"]*(20[0-9]{2}[-/年][0-9]{1,2}|v[0-9]+\.[0-9]+(\.[0-9]+)?|[0-9]{1,3}\.[0-9]%|[0-9]+(\.[0-9]+)?\s*万|LIVE|实时更新|Trusted by|Trusted By)[^"]*"'
FAKEDATA_OUT=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  m=$(grep -nE "$FAKEDATA_RE" "$f" 2>/dev/null \
        | grep -vE "$RE_COMMENT_SINGLE" | grep -v 'lint-ignore' | grep -v 'ui-allow' | sed '/^$/d' || true)
  [ -n "$m" ] && FAKEDATA_OUT="${FAKEDATA_OUT}${m}
"
done < <(find "$SRC" -name '*.kt' -type f 2>/dev/null | grep -vE '/(build|\.gradle|\.idea|\.)')

if [ -n "$FAKEDATA_OUT" ]; then
  hit WARN "FAKEDATA" "硬编码的伪状态/伪统计（日期、版本号、百分比、量级、LIVE、Trusted by）——没数据就是编的，用户会照着假信息做决定。按 §10：接真数据，或删" \
    "$(printf '%s' "$FAKEDATA_OUT" | sed '/^$/d' | head -20)"
fi

# ---------- 统计 ----------

echo ""
echo "════════════════════════════════════════════════════════"
printf 'ERROR: %s    WARN: %s\n' "$ERRORS" "$WARNS"

if [ "$ERRORS" -gt 0 ]; then
  echo "结论：有编译级/规则级问题，先修 ERROR。"
  _code=1
elif [ "$WARNS" -gt 0 ]; then
  echo "结论：能跑，但达不到项目 UI 标准。逐条过一遍 WARN。"
  _code=0
else
  echo "结论：干净。可以进入截图验收。"
  _code=0
fi

evidence_record "lint-ui" "$_code" \
  "errors=$ERRORS" "warns=$WARNS" "style=$STYLE" "target=$SRC"
exit "$_code"
