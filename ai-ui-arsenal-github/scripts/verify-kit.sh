#!/usr/bin/env bash
# verify-kit.sh —— 武器包自检
#
# 检查五类：
#   1. 结构    —— 每个 skill 的 name 与目录名一致、有 description
#   2. 引用    —— SKILL.md 里提到的 references/*.md|kt 真的存在
#   3. 残留    —— 已下线的 skill 不该再被引用
#   4. 行为    —— lint 在 m3e / md3 / 混用 / 自动判定四种场景下判定正确
#   5. 新增    —— 度量脚本自测通过、门禁阈值可判定、install 双宿主可解析
#
# v3.2 新增四组：
#   12. ACSIDE 靶子素材 —— 实拍图在位、两处一致、靶子与人格同源
#   13. 度量层修复      —— WCAG 量纲、色相归并、两个新阈值不许回退
#   14. Tool 人格基线   —— 实测色值、实测圆角、实测附录不许回退
#
# v3.3 新增两组：
#   17. 配色工程化      —— seed → 33 角色 + 成对 WCAG 校验
#   18. 非视觉质量      —— 状态/无障碍/性能/平台/内容；A11Y 规则用夹具验证
#
# 用法：bash scripts/verify-kit.sh
# 退出码：0 全部通过；1 有失败项

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0
FAIL=0
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# v3.9.1：自检里会实跑门禁，而门禁默认往「当前目录」写 .ui-evidence。
# 在包目录里跑自检 → 证据落在包里 → 打包时一起压进去（v3.9 交付包就这么脏的）。
# 这里把留痕根统一指到临时目录，隔离自检对源码树的写入。
export EVIDENCE_ROOT="$TMP/evidence-sink"

ok()   { printf '\033[32m  ok\033[0m %s\n' "$1"; PASS=$((PASS+1)); }
bad()  { printf '\033[31mFAIL\033[0m %s\n' "$1"; FAIL=$((FAIL+1)); }
head_() { printf '\n\033[1m%s\033[0m\n' "$1"; }

# ---------------------------------------------------------------- 1. 结构

head_ "1. 结构"
for d in "$ROOT"/core/skills/*/ "$ROOT"/web/skills/*/ "$ROOT"/android/skills/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  f="$d/SKILL.md"
  if [ ! -f "$f" ]; then bad "$name —— 缺 SKILL.md"; continue; fi
  declared="$(grep -m1 '^name:' "$f" | sed 's/^name:[[:space:]]*//' | tr -d '\r')"
  if [ "$declared" != "$name" ]; then
    bad "$name —— name 字段是 '$declared'，与目录名不一致"
  else
    ok "$name（name 一致）"
  fi
  if ! grep -q '^description:' "$f"; then
    bad "$name —— 缺 description"
  fi
done

# ---------------------------------------------------------------- 2. 引用

head_ "2. 引用完整性"
for d in "$ROOT"/core/skills/*/ "$ROOT"/web/skills/*/ "$ROOT"/android/skills/*/; do
  [ -d "$d" ] || continue
  name="$(basename "$d")"
  f="$d/SKILL.md"
  [ -f "$f" ] || continue
  # 找出所有 references/xxx 引用的文件
  refs="$(grep -oE 'references/[A-Za-z0-9_.-]+\.(md|kt|template)' "$f" | sort -u)"
  for r in $refs; do
    if [ -e "$d/$r" ]; then ok "$name → $r"
    else bad "$name → $r（引用了不存在的文件）"; fi
  done
done

# ---------------------------------------------------------------- 3. 残留

head_ "3. 残留检查"
# 已下线的 skill / 包名不该再被引用。
# 例外：根 README 的「版本对应关系」表要写历史，必须允许提到旧包名。
RETIRED="ai-ui-arsenal-v1|ai-ui-arsenal-v2|ui-design-android"
_retired_hits() {
  grep -rnE "$RETIRED" "$ROOT" --include="*.md" --include="*.sh" 2>/dev/null \
    | grep -v "scripts/verify-kit.sh" \
    | grep -v "/README.md:"
}
if _retired_hits | grep -q .; then
  bad "仍有已下线 skill 的残留引用"
  _retired_hits | head -5
else
  ok "无已下线 skill 的残留"
fi

# 同名 skill 冲突检查（v1 的真实 bug：两个包都装 m3e-ui）
head_ "3b. skill 名唯一性"
ALL_NAMES="$(grep -rh '^name:' "$ROOT"/core/skills/*/SKILL.md "$ROOT"/web/skills/*/SKILL.md \
                "$ROOT"/android/skills/*/SKILL.md 2>/dev/null \
             | sed 's/^name:[[:space:]]*//' | tr -d '\r' | sort)"
DUPES="$(echo "$ALL_NAMES" | uniq -d)"
if [ -n "$DUPES" ]; then
  bad "存在同名 skill（安装时会冲突）：$(echo "$DUPES" | tr '\n' ' ')"
else
  ok "全部 skill 名唯一（$(echo "$ALL_NAMES" | wc -l | tr -d ' ') 个）"
fi

# ---------------------------------------------------------------- 4. lint 行为

head_ "4. lint 行为"

# 每个场景用独立目录 —— 放一起会互相污染（MD3 场景会被 M3e.kt 里的 tween 误伤）
mkdir -p "$TMP/m3e" "$TMP/md3" "$TMP/mix"
cat > "$TMP/m3e/M3e.kt" <<'EOF'
import androidx.compose.animation.core.tween
@Composable fun A() { tween(300) }
EOF
cat > "$TMP/md3/Md3.kt" <<'EOF'
import androidx.compose.animation.core.tween
@Composable fun B() { tween(300) }
EOF
cat > "$TMP/mix/Mix.kt" <<'EOF'
import androidx.compose.material3.SplitButton
@Composable fun C() { SplitButton({}, {}) { Text("x") } }
EOF

LINT="$ROOT/android/scripts/lint-ui.sh"

if bash "$LINT" "$TMP/m3e" --style m3e >/dev/null 2>&1; then
  bad "M3E 手写 tween 应报错，但没报错"
else
  ok "M3E 手写 tween 应报错"
fi

if bash "$LINT" "$TMP/md3" --style md3 >/dev/null 2>&1; then
  ok "MD3 手写 tween 应放行"
else
  bad "MD3 手写 tween 应放行，但报错了"
  bash "$LINT" "$TMP/md3" --style md3 2>&1 | grep -E "ERROR" | head -3
fi

if bash "$LINT" "$TMP/mix" --style md3 >/dev/null 2>&1; then
  bad "MD3 混入 Expressive API 应报错"
else
  ok "MD3 混入 Expressive API 应报错"
fi

# ---------------------------------------------------------------- 5. 度量与门禁

head_ "5. 度量脚本"
MEASURE="$ROOT/android/scripts/measure.py"
if python3 "$ROOT/android/scripts/test_measure.py" > "$TMP/measure.log" 2>&1; then
  ok "measure.py 自测通过（$(grep -c '\[ok\]' "$TMP/measure.log") 项）"
else
  bad "measure.py 自测未通过"
  tail -20 "$TMP/measure.log"
fi

# 门禁必须能判定"坏屏"
GATE="$ROOT/android/scripts/ui-gate.sh"
python3 - "$TMP" <<'PYEOF'
import sys, numpy as np
from PIL import Image
tmp = sys.argv[1]
W, H = 411, 915
a = np.full((H, W, 3), np.array([250,250,250], dtype=float))
for (x, y) in [(20,100),(60,250),(30,400),(70,520)]:
    a[y:y+90, x:x+320] = [235,238,242]
Image.fromarray(a.astype(np.uint8)).save(f"{tmp}/bad.png")
PYEOF
if bash "$GATE" "$TMP/bad.png" >/dev/null 2>&1; then
  bad "门禁对'等重块'屏应判失败，却通过了"
else
  ok "门禁能识别焦点缺失（等重块屏判失败）"
fi

# 门禁必须能判定"好屏"——一个真实的、填满页面、有明显主角的布局
python3 - "$TMP" <<'PYEOF'
import sys, numpy as np
from PIL import Image
tmp = sys.argv[1]
W, H = 411, 915
a = np.full((H, W, 3), np.array([250,250,250], dtype=float))
a[0:90, 0:W] = [235,238,242]          # 通栏顶栏
a[130:330, 20:391] = [30,30,30]       # Hero（唯一焦点）
a[380:760, 20:391] = [232,236,244]    # 分组列表容器（surfaceContainer）
for y in (400, 500, 600):              # 三行 ListItem（等距）
    a[y:y+80, 34:78] = [120,120,120]   # 图标
    a[y+25:y+45, 95:300] = [60,60,60]  # 标题文字
a[790:860, 20:391] = [232,236,244]    # 次要区块
Image.fromarray(a.astype(np.uint8)).save(f"{tmp}/good.png")
PYEOF
if bash "$GATE" "$TMP/good.png" >/dev/null 2>&1; then
  ok "门禁对'有主角'屏判通过"
else
  bad "门禁对'有主角'屏却判失败"
  bash "$GATE" "$TMP/good.png" 2>&1 | grep -E "FAIL" | head -5
fi

# 门禁必须能识别 Lattice 病灶：内容被硬挪到中段，下半屏空着
python3 - "$TMP" <<'PYEOF'
import sys, numpy as np
from PIL import Image
tmp = sys.argv[1]
W, H = 1080, 2400
a = np.full((H, W, 3), np.array([250,250,252], dtype=float))
a[0:240, 0:W] = [243,244,248]          # AppBar
a[430:600, 54:300] = [226,229,238]     # 空状态图标（被顶到中段）
a[470:560, 340:740] = [32,33,36]       # 文案
Image.fromarray(a.astype(np.uint8)).save(f"{tmp}/float.png")
PYEOF
if bash "$GATE" "$TMP/float.png" >/dev/null 2>&1; then
  bad "门禁对'重心浮空'屏应判失败，却通过了"
else
  ok "门禁能识别重心浮空（下半屏大片空白）"
fi

# 门禁必须能识别"中间空一个大洞"（Lattice 实测 104.5dp 那处）
python3 - "$TMP" <<'PYEOF'
import sys, numpy as np
from PIL import Image
tmp = sys.argv[1]
W, H = 1080, 2400
a = np.full((H, W, 3), np.array([250,250,250], dtype=float))
a[200:500, 60:1020] = [235,238,242]    # 上面一块
a[1700:2000, 60:1020] = [235,238,242]  # 下面一块，中间空出 ~1200px
Image.fromarray(a.astype(np.uint8)).save(f"{tmp}/hole.png")
PYEOF
if bash "$GATE" "$TMP/hole.png" >/dev/null 2>&1; then
  bad "门禁对'中间大洞'屏应判失败，却通过了"
else
  ok "门禁能识别中间大洞（间隙离群）"
fi

# 单个 PNG 作为参数也要能跑（不是只有目录）
if bash "$GATE" "$TMP/good.png" >/dev/null 2>&1; then
  ok "门禁接受单个 PNG 路径"
else
  bad "门禁不接受单个 PNG 路径"
fi

# ---------------------------------------------------------------- 6. 脚本与安装

head_ "6. 脚本与安装"
for s in "$ROOT/install.sh" "$ROOT/android/scripts/lint-ui.sh" \
         "$ROOT/android/scripts/ui-render.sh" "$ROOT/android/scripts/ui-gate.sh"; do
  if bash -n "$s" 2>/dev/null; then ok "$(basename "$s") 语法通过"
  else bad "$(basename "$s") 语法错误"; fi
done

# ---------------------------------------------------------------- 6b. Expressive 层真实性

head_ "6b. Expressive 层真实性"

M3E_SKILL="$ROOT/android/skills/m3e-ui"

# 三份 Expressive 参考必须在
for r in expressive-shapes.md expressive-type.md expressive-motion.md; do
  if [ -f "$M3E_SKILL/references/$r" ]; then ok "参考存在：$r"
  else bad "缺参考：$r"; fi
done

# 人格层代码必须在
if [ -f "$ROOT/android/designsystem/Personality.kt" ]; then
  ok "人格层代码存在（Personality.kt）"
  for k in PersonalityColors PersonalityShape PersonalityType PersonalityMotion "val LocalPersonality"; do
    if grep -q "$k" "$ROOT/android/designsystem/Personality.kt"; then ok "人格层含 $k"
    else bad "人格层缺 $k"; fi
  done
else
  bad "缺人格层代码 Personality.kt"
fi

# 黄金样板必须真的用上 Expressive（不是只写名词）
GOLDEN="$M3E_SKILL/references/golden-screen.kt"
for k in "Emphasized" "MaterialShapes" "Morph(" "segmentedShapes" "indication = null" "performHapticFeedback"; do
  if grep -qF "$k" "$GOLDEN"; then ok "黄金样板用到 $k"
  else bad "黄金样板没用 $k —— 它自己就不是 Expressive"; fi
done

# 黄金样板不能引用不存在的 API（注释里提到不算引用）
if grep -nE 'MaterialExpressiveTheme' "$GOLDEN" "$ROOT/android/designsystem/AppTheme.kt" 2>/dev/null \
   | grep -vE ':[0-9]+:[[:space:]]*(//|\*|/\*)' | grep -q .; then
  bad "引用了不存在的 MaterialExpressiveTheme（material3 1.5.0 里没有这个函数）"
else
  ok "未引用不存在的 MaterialExpressiveTheme"
fi

# AppTheme 必须显式给满 30 个 Typography slot
EMPH=$(grep -cE "[a-zA-Z]+Emphasized\s*=" "$ROOT/android/designsystem/Type.kt")
if [ "$EMPH" -ge 15 ]; then ok "字阶显式设置了 $EMPH 个 Emphasized slot（应为 15）"
else bad "字阶只设了 $EMPH 个 Emphasized slot，应为 15"; fi

# lint 的新规则必须能抓到反例
mkdir -p "$TMP/m3e_real" "$TMP/m3e_fake"
cat > "$TMP/m3e_real/Real.kt" <<'EOF'
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.toShape
import androidx.graphics.shapes.Morph
@Composable fun A() {
    val morph = remember { Morph(MaterialShapes.Pill, MaterialShapes.Cookie9Sided) }
    Box(Modifier.clip(MaterialShapes.Circle.toShape())) {
        Text("x", style = MaterialTheme.typography.titleMediumEmphasized)
    }
}
EOF
cat > "$TMP/m3e_fake/Fake.kt" <<'EOF'
import androidx.compose.material3.MaterialShapes
import androidx.compose.material3.MaterialExpressiveTheme
import androidx.graphics.shapes.Morph
@Composable fun B() {
    val morph = Morph(MaterialShapes.Pill, MaterialShapes.Circle)
    Box(Modifier.clip(MaterialShapes.Cookie9Sided)) {
        Text("x", style = MaterialTheme.typography.titleMedium)
    }
}
EOF

L2="$ROOT/android/scripts/lint-ui.sh"
out="$("$L2" "$TMP/m3e_fake" --style m3e 2>&1 || true)"
if echo "$out" | grep -q "MaterialExpressiveTheme"; then
  ok "lint 能抓到不存在的 MaterialExpressiveTheme"
else
  bad "lint 抓不到 MaterialExpressiveTheme"
fi
if echo "$out" | grep -q "RoundedPolygon"; then
  ok "lint 能抓到 MaterialShapes 缺 .toShape()"
else
  bad "lint 抓不到 MaterialShapes 缺 .toShape()"
fi

out2="$("$L2" "$TMP/m3e_real" --style m3e 2>&1 || true)"
if echo "$out2" | grep -q "Emphasized"; then
  bad "lint 对用了 Emphasized 的代码仍报'没有 Emphasized 字阶'"
else
  ok "lint 不误报 Emphasized 字阶"
fi
if echo "$out2" | grep -q "RoundedPolygon"; then
  bad "lint 对合法的 MaterialShapes.toShape() 误报"
else
  ok "lint 不误报合法的 MaterialShapes.toShape()"
fi

# 参考图必须带来源说明
if [ -f "$ROOT/templates/reference/SOURCES.md" ]; then
  ok "参考图有来源与许可说明（SOURCES.md）"
else
  bad "缺参考图来源说明 SOURCES.md"
fi
IMG_CNT=$(find "$ROOT/templates/reference/" -type f 2>/dev/null | grep -ciE '\.(png|jpg|jpeg)$')
if [ "$IMG_CNT" -ge 2 ]; then ok "参考图 $IMG_CNT 张"
else bad "参考图只有 $IMG_CNT 张，至少 2 张"; fi

if bash "$ROOT/install.sh" --help >/dev/null 2>&1; then
  ok "install.sh --help 可运行"
else
  bad "install.sh --help 不可运行"
fi

# install 必须支持双宿主
if bash "$ROOT/install.sh" --help 2>&1 | grep -q "mcode"; then
  ok "install.sh 支持 MCode 宿主"
else
  bad "install.sh 未提及 MCode 宿主"
fi

# 冲突检测：同名 skill 必须报错而不是静默跳过
head_ "7. 安装冲突检测"
FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME/.claude/skills/m3e-ui"
if HOME="$FAKE_HOME" bash "$ROOT/install.sh" --target claude --track android \
     > "$TMP/install.log" 2>&1; then
  bad "同名 skill 已存在时应报错退出，却返回成功"
elif grep -q "冲突" "$TMP/install.log"; then
  ok "同名 skill 冲突时报错（不再静默跳过）"
else
  bad "同名 skill 冲突时未给出冲突提示"
  tail -5 "$TMP/install.log"
fi

# --dry-run 不应写文件
head_ "8. dry-run 不写文件"
DRY_HOME="$TMP/dry"
mkdir -p "$DRY_HOME"
dry_rc=0
HOME="$DRY_HOME" bash "$ROOT/install.sh" --target mcode --track android --dry-run \
  > "$TMP/dry.log" 2>&1 || dry_rc=$?
if [ "$dry_rc" -ne 0 ]; then
  bad "--dry-run 执行失败（退出码 $dry_rc）"
  tail -10 "$TMP/dry.log"
elif [ -d "$DRY_HOME/.mavis/skills" ] && [ -n "$(ls -A "$DRY_HOME/.mavis/skills" 2>/dev/null)" ]; then
  bad "--dry-run 写入了文件"
else
  ok "--dry-run 未写入任何文件，且执行成功"
fi

# ---------------------------------------------------------------- 9. 回归：v3.1 修过的问题不许回退

head_ "9. 回归用例"

LINT2="$ROOT/android/scripts/lint-ui.sh"

# 9.1 注释里提到 API 不该被判成 ERROR
mkdir -p "$TMP/cmt"
cat > "$TMP/cmt/C.kt" <<'EOF'
// 旧写法：tween(300, FastOutSlowInEasing) —— 已废弃，改用 motionScheme
// 圆形底座用 MaterialShapes.Circle，比 RoundedCornerShape(50) 好看
// 这里应该用 Morph(Cookie9Sided, Circle) 做形变
@Composable fun A() { Text("x") }
EOF
out_cmt="$(bash "$LINT2" "$TMP/cmt" --style m3e 2>&1 || true)"
if echo "$out_cmt" | grep -qE "ERROR \[(MOTION|API|MORPH)\]"; then
  bad "注释里的 API 被判成 ERROR（v3.1 已修，不许回退）"
  echo "$out_cmt" | grep -E "ERROR \[" | head -3
else
  ok "注释里的 API 不被判成 ERROR"
fi

# 9.2 真实代码里的 tween 仍必须被抓到（防止过度豁免）
mkdir -p "$TMP/real"
cat > "$TMP/real/R.kt" <<'EOF'
import androidx.compose.animation.core.tween
@Composable fun B() { tween(300) }
EOF
if bash "$LINT2" "$TMP/real" --style m3e >/dev/null 2>&1; then
  bad "真实代码里的 tween 没被抓到（过度豁免）"
else
  ok "真实代码里的 tween 仍被 ERROR 拦下"
fi

# 9.3 风格判定必须扫全工程（designsystem 在被检目录之外时仍判 M3E）
#     且必须大小写不敏感：真实项目里常见只出现小写属性 `motionScheme`
#     （`MaterialTheme.motionScheme`），不出现类名 `MotionScheme`。
mkdir -p "$TMP/proj/app/src/main/java" "$TMP/proj/ui/designsystem"
: > "$TMP/proj/settings.gradle.kts"
cat > "$TMP/proj/ui/designsystem/AppTheme.kt" <<'EOF'
val scheme = MaterialTheme.motionScheme.defaultSpatialSpec<Float>()
EOF
cat > "$TMP/proj/app/src/main/java/Ui.kt" <<'EOF'
@Composable fun Screen() { Text("x") }
EOF
det="$(bash "$LINT2" "$TMP/proj/app/src/main/java" 2>&1 | grep '风格层' || true)"
if echo "$det" | grep -q "m3e"; then
  ok "designsystem 在目录外、且只有小写 motionScheme 时仍判 M3E"
else
  bad "designsystem 在目录外 / 小写 motionScheme 时被误判为 MD3 —— Expressive 检查会整块静默失效"
  echo "$det"
fi

# 9.4 底部留白：短列表不阻塞，重心浮空仍阻塞
python3 - "$TMP" <<'PYEOF2'
import sys, numpy as np
from PIL import Image
tmp = sys.argv[1]
W, H = 411, 915
a = np.full((H, W, 3), np.array([250,250,250], dtype=float))
a[0:90, 0:W] = [235,238,242]
a[130:300, 20:391] = [30,30,30]
a[330:420, 20:391] = [232,236,244]
Image.fromarray(a.astype(np.uint8)).save(f"{tmp}/shortlist.png")
b = np.full((H, W, 3), np.array([250,250,250], dtype=float))
b[0:90, 0:W] = [235,238,242]          # 通栏顶栏 → 内容从顶部开始
b[130:300, 20:391] = [30,30,30]
b[330:420, 20:391] = [232,236,244]
Image.fromarray(b.astype(np.uint8)).save(f"{tmp}/shortlist2.png")
c = np.full((H, W, 3), np.array([250,250,250], dtype=float))
c[250:380, 20:391] = [30,30,30]      # 内容被推到中段：上方 27% 空，下方 58% 空
c[405:455, 20:391] = [232,236,244]
Image.fromarray(c.astype(np.uint8)).save(f"{tmp}/floated.png")
PYEOF2
if bash "$ROOT/android/scripts/ui-gate.sh" "$TMP/shortlist2.png" >/dev/null 2>&1; then
  ok "短滚动列表不再被底部留白误伤（v3.1 已修）"
else
  bad "短滚动列表被底部留白误伤 —— 门禁会逼人每次用 --skip-gate"
fi
if bash "$ROOT/android/scripts/ui-gate.sh" "$TMP/floated.png" >/dev/null 2>&1; then
  bad "内容被推到中段（上下都空）的屏没有被拦下 —— 重心浮空检出不到了"
else
  ok "重心浮空（内容被推到中段）仍被拦下"
fi

# 9.4b 空屏必须判失败 —— v3.9.5 修的「空集判真」
# 历史 bug：所有判据都是「越界才失败」，一个什么都没画的屏没有任何指标越界，
# 于是输出「全部通过 ✅」。纯空白 PNG 拿满分 = 门禁给要消灭的东西打最高分。
python3 - "$TMP" <<'PYEOF3'
import sys
import numpy as np
from PIL import Image
tmp = sys.argv[1]
W, H = 411, 915
# 真正的空屏：整张纯背景色
Image.fromarray(np.full((H, W, 3), 250, dtype=np.uint8)).save(f"{tmp}/blank.png")
# 近乎空屏：一个 50x20 的小方块（内容面积 0.27%）
a = np.full((H, W, 3), 250, dtype=np.uint8)
a[440:460, 180:230] = [30, 30, 30]
Image.fromarray(a).save(f"{tmp}/speck.png")
PYEOF3
if bash "$ROOT/android/scripts/ui-gate.sh" "$TMP/blank.png" >/dev/null 2>&1; then
  bad "纯空白截图被判「全部通过」—— 门禁给空屏打满分（v3.9.5 的 bug 回退了）"
else
  ok "纯空白截图被拦下（空屏不再拿满分）"
fi
if bash "$ROOT/android/scripts/ui-gate.sh" "$TMP/speck.png" >/dev/null 2>&1; then
  bad "只有一个 50x20 小方块的屏被判通过 —— 内容面积下限失效"
else
  ok "近乎空屏（内容面积 0.27%）被拦下"
fi
if python3 "$ROOT/android/scripts/measure.py" --json "$TMP/blank.png" 2>/dev/null \
     | grep -q '"content_area_pct": 0.0'; then
  ok "度量层输出 content_area_pct（判空的依据）"
else
  bad "度量层缺少 content_area_pct —— 空屏无法被度量"
fi

# 9.5 强调色/彩色面积指标必须存在
if python3 "$ROOT/android/scripts/measure.py" "$TMP/shortlist2.png" 2>/dev/null \
     | grep -q "画面彩色占比"; then
  ok "度量层输出了「画面彩色占比」"
else
  bad "度量层缺少「画面彩色占比」指标"
fi

# ---------------------------------------------------------------- 10. 人格层必须真的接线

head_ "10. 人格层接线"

PERS="$ROOT/android/designsystem/Personality.kt"
THEME="$ROOT/android/designsystem/AppTheme.kt"

if [ ! -f "$ROOT/android/designsystem/Type.kt" ]; then
  bad "缺 Type.kt（字阶工厂）"
else
  ok "字阶工厂存在（Type.kt）"
fi

# 四件套都要真的接到 MaterialTheme 上
for pair in "colors.toColorScheme:色" "shape.toShapes:形" "typography:字"; do
  key="${pair%%:*}"; label="${pair##*:}"
  if grep -q "$key" "$THEME"; then
    ok "人格层的「$label」接进了 MaterialTheme"
  else
    bad "人格层的「$label」没有接进 MaterialTheme —— 改了人格界面不会变"
  fi
done

if grep -q "LocalPersonality provides" "$THEME"; then
  ok "LocalPersonality 已注入"
else
  bad "LocalPersonality 没注入"
fi

# 人格必须有两套以上档案（否则"换人格"是空话）
PERS_CNT=$(grep -cE "^fun (classic|tool|.*)Personality\(" "$PERS" || true)
if [ "${PERS_CNT:-0}" -ge 2 ]; then
  ok "提供了 $PERS_CNT 套人格档案"
else
  bad "人格档案少于 2 套 —— 换人格无从谈起"
fi

# 动效 token 必须"可被取用"：只定义参数不提供入口 = 死 token
if grep -q "fun <T> bouncySpatial()" "$PERS" && grep -q "fun <T> short(" "$PERS"; then
  ok "PersonalityMotion 提供类型化弹簧/时长入口"
else
  bad "PersonalityMotion 只有参数没有取用入口 —— 时长 token 是死的"
fi
if grep -q "durationMillis" "$LINT" && grep -q "rememberInfiniteTransition" "$LINT"; then
  ok "lint 覆盖手写时长 / 无限动效 / 缺 spec"
else
  bad "lint 没覆盖手写时长或无限动效"
fi
MOTION_DOC="$ROOT/android/skills/m3e-ui/references/expressive-motion.md"
if grep -q "范式 D" "$MOTION_DOC" && grep -q "areAnimatorsEnabled" "$MOTION_DOC"; then
  ok "动效文档含列表编排 / 容器变换 / 降级策略"
else
  bad "动效文档缺少列表编排或 reduced-motion 降级"
fi

# DESIGN.md 模板里的人格字段必须真实存在于 Personality.kt
TMPL="$ROOT/templates/DESIGN.md.template"
FIELDS=$(grep -oE 'Personality(Colors|Shape|Type)\.[a-zA-Z]+' "$TMPL" | sort -u)
MISSING=""
for fld in $FIELDS; do
  prop="${fld##*.}"
  if ! grep -q "val $prop" "$PERS"; then
    MISSING="$MISSING $prop"
  fi
done
if [ -z "$MISSING" ]; then
  ok "DESIGN.md 模板的人格字段与 Personality.kt 一一对应（$(echo "$FIELDS" | wc -l | tr -d ' ') 个）"
else
  bad "DESIGN.md 模板引用了 Personality.kt 里不存在的字段：$MISSING"
fi

# ---------------------------------------------------------------- 11. 交付链路

head_ "11. 交付链路"

# 设计方向技能必须自带模板与样本
DD="$ROOT/android/skills/android-design-direction"
[ -f "$DD/references/DESIGN.md.template" ] \
  && ok "设计方向技能自带 DESIGN.md.template" \
  || bad "设计方向技能缺 DESIGN.md.template（装完就找不到模板）"
SAMPLE_CNT=$(find "$DD/references/samples/" -type f 2>/dev/null | grep -ciE '\.(png|jpg|jpeg)$' || echo 0)
if [ "${SAMPLE_CNT:-0}" -ge 4 ]; then
  ok "设计方向技能自带 $SAMPLE_CNT 张靶子样本"
else
  bad "设计方向技能样本不足（只有 ${SAMPLE_CNT:-0} 张，至少 4 张）"
fi
[ -f "$DD/references/samples/SAMPLES.md" ] \
  && ok "样本目录有准入规则（SAMPLES.md）" \
  || bad "样本目录缺 SAMPLES.md（没有准入闸门）"

# install 必须真的把模板与参考图装进项目
rm -rf "$TMP/proj2" && mkdir -p "$TMP/proj2"
if (cd "$TMP/proj2" && HOME="$TMP/home2" bash "$ROOT/install.sh" --project --target mcode --track android >/dev/null 2>&1); then
  if [ -f "$TMP/proj2/DESIGN.md.template" ]; then
    ok "install 把 DESIGN.md.template 装进了项目"
  else
    bad "install 没装 DESIGN.md.template"
  fi
  REF_INSTALLED=$(find "$TMP/proj2/reference/" -type f 2>/dev/null | grep -ciE '\.(png|jpg|jpeg)$' || echo 0)
  if [ "${REF_INSTALLED:-0}" -ge 4 ]; then
    ok "install 把 $REF_INSTALLED 张靶子参考图装进了项目 reference/"
  else
    bad "install 没装 reference/ 参考图（只有 ${REF_INSTALLED:-0} 张）"
  fi
else
  bad "install --project 执行失败"
fi

# 版本矩阵必须是唯一事实源，且各处口径一致
VM="$ROOT/android/skills/m3e-ui/references/version-matrix.md"
[ -f "$VM" ] && ok "版本矩阵文件存在（唯一事实源）" || bad "缺 version-matrix.md"
# 注意：不能用 `grep -rq … | grep -v`——-q 不输出任何行，整条判定永远为假，
# 这个检查会变成"永远通过"的假绿灯。先取结果再判空。
_old_kotlin="$(grep -rn "Kotlin 2.2+" "$ROOT/android" "$ROOT/templates" 2>/dev/null \
               | grep -v "version-matrix.md" || true)"
if [ -n "$_old_kotlin" ]; then
  bad "仍有地方写着 Kotlin 2.2+（实测是 2.3.21）"
else
  ok "没有残留的 Kotlin 2.2+ 口径"
fi

# ------------------------------------------- 12. ACSIDE 靶子素材（v3.2）

head_ "12. ACSIDE 靶子素材"

REFDIR="$ROOT/templates/reference"
SAMPLEDIR="$ROOT/android/skills/android-design-direction/references/samples"
# 主靶子 3 张在顶层，其余在 extra/
ACS_MAIN="acs-home-light.jpg golden-filled.png golden-empty.png"
ACS_EXTRA="acs-home-dark.jpg acs-settings-dark.jpg"

for img in $ACS_MAIN; do
  [ -f "$REFDIR/$img" ] && ok "templates/reference/$img 存在" \
                       || bad "templates/reference/$img 缺失"
  [ -f "$SAMPLEDIR/$img" ] && ok "技能 samples/$img 存在" \
                           || bad "技能 samples/$img 缺失"
done
for img in $ACS_EXTRA; do
  [ -f "$REFDIR/extra/$img" ] && ok "templates/reference/extra/$img 存在" \
                              || bad "templates/reference/extra/$img 缺失"
  [ -f "$SAMPLEDIR/extra/$img" ] && ok "技能 samples/extra/$img 存在" \
                                  || bad "技能 samples/extra/$img 缺失"
done

# 两处必须逐字节一致，否则项目里装出来的和技能里教的不一样
for img in $ACS_MAIN $ACS_EXTRA golden-filled.png golden-empty.png; do
  case "$img" in
    acs-home-dark.jpg|acs-settings-dark.jpg) img="extra/$img" ;;
  esac
  if [ -f "$REFDIR/$img" ] && [ -f "$SAMPLEDIR/$img" ] \
     && cmp -s "$REFDIR/$img" "$SAMPLEDIR/$img"; then
    ok "$img 两处内容一致"
  else
    bad "$img 两处内容不一致（templates 与技能 samples 脱节）"
  fi
done

# 靶子图的色板必须已经跟 Tool 人格同源（不再是 M3 baseline 的 #6750A4 紫）
if python3 - "$REFDIR/golden-filled.png" <<'PYEOF2' 2>/dev/null
import sys
from collections import Counter
from PIL import Image
c = Counter(Image.open(sys.argv[1]).convert("RGB").getdata())
hit = [rgb for rgb in c if abs(rgb[0]-0x67)<6 and abs(rgb[1]-0x50)<6 and abs(rgb[2]-0xA4)<6]
sys.exit(0 if not hit else 1)
PYEOF2
then
  ok "靶子图已迁移到 Tool 人格色板（不再残留 M3 baseline 的 #6750A4）"
else
  bad "靶子图仍用 M3 baseline 的 #6750A4 紫，与 Tool 人格脱节"
fi

# SAMPLES.md 必须带上实测准入结果（尤其 ObtainX 超标那两行）
SAMPLES="$SAMPLEDIR/SAMPLES.md"
if grep -q "41.3%" "$SAMPLES" && grep -q "22.2%" "$SAMPLES"; then
  ok "SAMPLES.md 带上了实测准入结果（含 ObtainX 超标数据）"
else
  bad "SAMPLES.md 没有实测准入数据 —— 准入检查还是靠感觉"
fi
if grep -q "acs-home-light" "$SAMPLES" && grep -q "看什么" "$SAMPLES"; then
  ok "SAMPLES.md 写明了每张 ACSIDE 图看什么"
else
  bad "SAMPLES.md 没写 ACSIDE 图的看点"
fi
if grep -q "ACSIDE" "$REFDIR/SOURCES.md"; then
  ok "SOURCES.md 记录了 ACSIDE 的来源与许可"
else
  bad "SOURCES.md 没记录 ACSIDE 的来源"
fi

# ------------------------------------- 13. 度量层修复必须还在（防回退）

head_ "13. 度量层修复（防回退）"

MEASURE="$ROOT/android/scripts/measure.py"
GATE="$ROOT/android/scripts/ui-gate.sh"

# ① rel_luminance 必须做 0-255 → 0-1 归一化
if grep -q "255.0" "$MEASURE" && grep -A6 "def rel_luminance" "$MEASURE" | grep -q "255"; then
  ok "rel_luminance 做了量纲归一化（WCAG 对比度不是天文数字）"
else
  bad "rel_luminance 没有归一化 —— 对比度上限会被算成千万级"
fi

# ② 色相归并不能再有"写回原区间"的写法（那会丢像素）
if grep -v '^[[:space:]]*#' "$MEASURE" | grep -q "merged\[j\] = (lo, hi)"; then
  bad "色相归并仍在写回原区间（被吸收的桶像素会丢失）"
else
  ok "色相归并不再丢弃像素"
fi
if grep -q "_merge_hue_buckets" "$MEASURE" && grep -q "_significant_hue_buckets" "$MEASURE"; then
  ok "色相分族用了新的归并 + 噪点过滤实现"
else
  bad "色相分族没有用新的归并实现"
fi

# ③ 两个新阈值必须真的进了门禁判定
for key in chromatic_area_pct accent_area_pct; do
  if grep -qF "\"key\": \"$key\"" "$GATE"; then
    ok "ui-gate.sh 接入了 $key 阈值"
  else
    bad "ui-gate.sh 没接入 $key —— 准入条件只是打印，不是判定"
  fi
done

# ④ 回归用例必须还在
if grep -q "case_bugfix_regression" "$ROOT/android/scripts/test_measure.py"; then
  ok "measure.py 回归用例包含 v3.2 的两个 bug"
else
  bad "measure.py 回归用例被删了 —— 这两个 bug 会再犯"
fi

# ------------------------------------- 13b. Token 层不该被字面量规则误伤

head_ "13b. Token 层字面量豁免"

LINT="$ROOT/android/scripts/lint-ui.sh"
TDIR="$TMP/tokentest/app/src/main/java/com/demo"
mkdir -p "$TDIR/ui/designsystem" "$TDIR/ui/screen"
cat > "$TDIR/ui/designsystem/Tokens.kt" <<'KTOK'
package com.example.ui.designsystem
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
object Tokens {
    val cardInset = 12.dp
    val primary = Color(0xFF2563EB)
}
KTOK
cat > "$TDIR/ui/screen/Home.kt" <<'KHOME'
package com.example.ui.screen
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
fun pad() = 16.dp
val c = Color(0xFFFF0000)
KHOME

LTOK="$(bash "$LINT" "$TMP/tokentest/app/src/main/java" 2>&1)"
if printf '%s' "$LTOK" | grep -q "designsystem/Tokens.kt"; then
  bad "Token 定义文件被判了「应改用 Token」——自相矛盾的指导，AI 会把自己的 Token 掏空"
else
  ok "Token 定义文件不被字面量规则误伤（v3.2 已修）"
fi
if printf '%s' "$LTOK" | grep -q "screen/Home.kt"; then
  ok "界面代码里的 dp/色值字面量仍被拦下（豁免只作用于 Token 层）"
else
  bad "界面代码的字面量没被拦下 —— 豁免开太大了"
fi

# ------------------------------------- 13c. 新阈值默认只警告（v3.2 决定）

head_ "13c. 彩色阈值默认不阻塞"

# 这两条会改变所有老项目的判定结果（度量口径在 v3.2 修过），
# 直接阻塞会让存量项目一夜之间交付不了 → 默认警告级，--strict-color 才阻塞。
if grep -q '"level": "block" if strict_color else "warn"' "$GATE"; then
  ok "彩色/强调色两条阈值默认是警告级，可提升为阻塞"
else
  bad "彩色/强调色阈值没有分级 —— 会直接拦死存量项目"
fi
if grep -q -- "--strict-color" "$GATE"; then
  ok "ui-gate.sh 提供 --strict-color 开关"
else
  bad "ui-gate.sh 缺 --strict-color 开关"
fi

# 造两张图：a 只有"彩色类建议"，b 是干净的通过屏。
# 用来防两个回退：① 建议级不阻塞；② 上一屏的建议不串到下一屏。
GW="$TMP/gatewarn"
mkdir -p "$GW"
python3 - "$GW" <<'PYEOF2' 2>/dev/null
import os, sys
import numpy as np
from PIL import Image
out = sys.argv[1]
W, H = 411, 915
a = np.full((H, W, 3), (250, 250, 250), dtype=np.uint8)
a[40:660, 20:391] = (40, 40, 40)      # hero → 焦点比 ≈3.1
a[690:900, 20:391] = (37, 99, 235)    # 蓝色块 → 彩色占比 ≈21%
Image.fromarray(a).save(os.path.join(out, "a-colorwarn.png"))
b = np.full((H, W, 3), (250, 250, 250), dtype=np.uint8)
b[0:90, 0:W] = (235, 238, 242)
b[130:330, 20:391] = (30, 30, 30)
b[380:760, 20:391] = (232, 236, 244)
for y in (400, 500, 600):
    b[y:y+80, 34:78] = (120, 120, 120)
    b[y+25:y+45, 95:300] = (60, 60, 60)
b[790:860, 20:391] = (232, 236, 244)
Image.fromarray(b).save(os.path.join(out, "b-clean.png"))
PYEOF2
gate_rc=0
bash "$GATE" "$GW" > "$TMP/gatewarn.log" 2>&1 || gate_rc=$?
clean_block="$(awk '/── b-clean.png/{f=1;next} /^── /{f=0} /^=====/{f=0} f' "$TMP/gatewarn.log")"
if [ "$gate_rc" -eq 0 ] && ! printf '%s' "$clean_block" | grep -q "建议"; then
  ok "彩色建议默认不阻塞，且不会串到下一屏（v3.2 维护修复）"
else
  bad "彩色建议要么误拦了，要么串到下一屏（退出码 $gate_rc）"
  cat "$TMP/gatewarn.log"
fi
if bash "$GATE" --strict-color "$GW/a-colorwarn.png" >/dev/null 2>&1; then
  bad "--strict-color 没有把彩色超标提升为阻塞项"
else
  ok "--strict-color 下彩色超标会被拦下"
fi

# demo 项目里的 designsystem 副本必须和 android/ 那份逐字节一致
# （v3.2 修过一次真实脱节：demo 副本还是旧色板 #2563EB，
#   用户从 demo 起手就会拿到被这一轮废弃的艳蓝）
DEMO="$ROOT/templates/m3e-demo-project/designsystem"
for f in "$ROOT/android/designsystem"/*.kt; do
  base="$(basename "$f")"
  if [ ! -f "$DEMO/$base" ]; then
    continue   # demo 是 M3E 取向，Md3Tokens 不强制要求
  fi
  if cmp -s "$f" "$DEMO/$base"; then
    ok "demo 副本 $base 与 android/ 侧一致"
  else
    bad "demo 副本 $base 与 android/ 侧脱节 —— 用户从 demo 起手会拿到过时的值"
  fi
done

# ------------------------------------- 14. Tool 人格实测基线（v3.2）

head_ "14. Tool 人格实测基线"

# 实测强调色必须是低饱和靛蓝，而不是 S=100% 的艳蓝
if grep -q "primary = Color(0xFF4D5C95)" "$PERS"; then
  ok "Tool 浅色强调色 = #4D5C95（实测值）"
else
  bad "Tool 浅色强调色不是实测值 #4D5C95"
fi
if grep -q "primary = Color(0xFFB6C6FF)" "$PERS"; then
  ok "Tool 深色强调色 = #B6C6FF（实测值）"
else
  bad "Tool 深色强调色不是实测值 #B6C6FF"
fi
# 旧的艳蓝不能残留
if grep -q "0xFF2563EB" "$PERS"; then
  bad "Tool 色板里还残留旧的 S=100% 艳蓝 #2563EB"
else
  ok "旧的艳蓝 #2563EB 已清除"
fi

# 圆角刻度必须是实测值
if grep -A10 "val shape = PersonalityShape(" "$PERS" | grep -q "corner = 12.dp"; then
  ok "Tool 卡片圆角 = 12dp（实测值）"
else
  bad "Tool 卡片圆角不是实测值 12dp"
fi

# 两份 DESIGN.md.template 的实测基线附录必须一致
A="$ROOT/android/skills/android-design-direction/references/DESIGN.md.template"
B="$ROOT/templates/DESIGN.md.template"
if grep -q "Tool 档案的实测基线" "$A" && grep -q "Tool 档案的实测基线" "$B"; then
  ok "两份 DESIGN.md.template 都带实测基线附录"
else
  bad "DESIGN.md.template 缺实测基线附录"
fi
if [ -f "$A" ] && [ -f "$B" ] && cmp -s <(sed -n '/## 附：Tool/,$p' "$A") <(sed -n '/## 附：Tool/,$p' "$B"); then
  ok "两份 DESIGN.md.template 的实测基线附录一致"
else
  bad "两份 DESIGN.md.template 的实测基线附录不一致"
fi

# mobile-principles 必须含视频带来的那几条
MP="$ROOT/android/skills/android-design-direction/references/mobile-principles.md"
MP_KEYS="48dp 右滑返回 底部弹层 一屏只做一件事 卡片套卡片 Mobbin"
MISSING=""
for k in $MP_KEYS; do
  grep -q "$k" "$MP" || MISSING="$MISSING $k"
done
if [ -z "$MISSING" ]; then
  ok "mobile-principles.md 含全部关键条目（导航/手势/弹层/内容/参考图）"
else
  bad "mobile-principles.md 缺条目：$MISSING"
fi

# --------------------------------------------- 15. 版本口径必须三处一致
#
# 这 kit 踩过"版本口径四处打架"的坑（AGP 9.1.0 / Kotlin 2.2+ / compileSdk 37 混着说），
# 所以版本号本身也锁死：三处必须一致，不一致直接报错。

head_ "15. 版本口径"

DIR_VER="$(basename "$ROOT" | sed -n 's/^ai-ui-arsenal-\(v[0-9][0-9.]*\)$/\1/p')"
# 开源后两种合法形态：zip 交付目录带版本号（ai-ui-arsenal-v3.9.13），
# git clone 出的仓库目录不带（ai-ui-arsenal）。后者不是错误。
REPO_FORM=false
[ "$(basename "$ROOT")" = "ai-ui-arsenal" ] && REPO_FORM=true
README_VER="$(grep -m1 '^# AI UI 武器包 ' "$ROOT/README.md" | sed 's/^# AI UI 武器包 //')"
CHANGELOG_VER="$(grep -m1 '^## v' "$ROOT/CHANGELOG.md" | sed 's/^## //; s/ .*//')"

if [ -n "$DIR_VER" ]; then
  ok "目录名版本 = $DIR_VER"
elif $REPO_FORM; then
  ok "目录名 = ai-ui-arsenal（git 仓库形态，不带版本号）"
else
  bad "目录名不是 ai-ui-arsenal 或 ai-ui-arsenal-vX.Y 形式（实际：$(basename "$ROOT")）"
fi
if [ -n "$README_VER" ]; then
  ok "README 标题版本 = $README_VER"
else
  bad "README 标题没写版本号"
fi
if [ -n "$CHANGELOG_VER" ]; then
  ok "CHANGELOG 最新版本 = $CHANGELOG_VER"
else
  bad "CHANGELOG 没有版本节"
fi
if [ -n "$DIR_VER" ] && [ "$DIR_VER" = "$README_VER" ] && [ "$DIR_VER" = "$CHANGELOG_VER" ]; then
  ok "三处版本号一致（$DIR_VER）"
elif $REPO_FORM && [ -n "$README_VER" ] && [ "$README_VER" = "$CHANGELOG_VER" ]; then
  ok "版本号一致（仓库形态：README=$README_VER CHANGELOG=$CHANGELOG_VER）"
else
  bad "版本号三处不一致 —— 目录=$DIR_VER README=$README_VER CHANGELOG=$CHANGELOG_VER"
fi

# ------------------------------------- 16. 读取预算（v3.2 降耗，防回退）

head_ "16. 读取预算"

SKILLDIR="$ROOT/android/skills"
BUDGET_SKILLS="android-design-direction m3e-ui md3-ui miuix-ui compose-ui android-ui-visual"
MISSING=""
for sk in $BUDGET_SKILLS; do
  grep -q "读取预算" "$SKILLDIR/$sk/SKILL.md" 2>/dev/null || MISSING="$MISSING $sk"
done
if [ -z "$MISSING" ]; then
  ok "$(echo "$BUDGET_SKILLS" | wc -w | tr -d ' ') 个 Android 技能都有「读取预算表」"
else
  bad "这些技能缺读取预算表：$MISSING"
fi

# 速查卡必须在
if [ -f "$ROOT/android/designsystem/personality-api.md" ]; then
  ok "personality-api.md 字段速查存在"
else
  bad "缺 personality-api.md —— AI 又要去读 8.7k token 的源码"
fi

# anti-slop 必须拆成"只含脚本判不了的"
if [ -f "$SKILLDIR/m3e-ui/references/anti-slop-automated.md" ]; then
  ok "anti-slop 拆出了自动化规则单独一份"
else
  bad "缺 anti-slop-automated.md —— 必读文档又变长了"
fi
if grep -q "脚本判不了" "$SKILLDIR/m3e-ui/references/anti-slop.md"; then
  ok "anti-slop.md 已声明只含脚本判不了的条目"
else
  bad "anti-slop.md 没声明范围"
fi

# golden-screen.kt 必须有行号索引
if grep -q "行号索引" "$SKILLDIR/m3e-ui/references/golden-screen.kt"; then
  ok "golden-screen.kt 有行号索引（可按片段读）"
else
  bad "golden-screen.kt 缺行号索引 —— AI 会整份读 6.6k"
fi

# 参考图必须分层：主靶子 3 张，其余在 extra/
SAMP="$SKILLDIR/android-design-direction/references/samples"
MAIN_N=$(ls "$SAMP" 2>/dev/null | grep -ciE '\.(png|jpg|jpeg)$' || echo 0)
EXTRA_N=$(ls "$SAMP/extra" 2>/dev/null | grep -ciE '\.(png|jpg|jpeg)$' || echo 0)
if [ "${MAIN_N:-0}" -le 3 ] && [ "${EXTRA_N:-0}" -ge 5 ]; then
  ok "参考图分层正确（主靶子 ${MAIN_N} 张 + extra ${EXTRA_N} 张）"
else
  bad "参考图分层不对（主靶子 ${MAIN_N:-0} 张 / extra ${EXTRA_N:-0} 张），应为 ≤3 + ≥5"
fi

# 主靶子图片不能太大（一张 1080 宽 ≈ 3.4k tokens）
if python3 - "$SAMP" <<'PYEOF2' 2>/dev/null
import sys
from pathlib import Path
from PIL import Image
bad = []
for p in Path(sys.argv[1]).glob("*.*"):
    if p.suffix.lower() in (".png", ".jpg", ".jpeg"):
        w, _ = Image.open(p).size
        if w > 800:
            bad.append(f"{p.name}={w}")
sys.exit(0 if not bad else 1)
PYEOF2
then
  ok "主靶子图宽度 ≤ 800（单张 token 成本可控）"
else
  bad "主靶子图太宽 —— 单张就 3k+ tokens，缩到 720 宽"
fi

# 交付包里不该有 build 产物
if find "$ROOT" -path "*/build/*" -type f 2>/dev/null | grep -q .; then
  bad "kit 里有 build/ 产物（跑一次 test_measure.py 就会生成）—— 打包前必须清掉"
else
  ok "kit 里没有 build/ 残留"
fi

# v3.9.1：门禁留痕同样是运行产物，不该躺在交付包里。
# 在包目录里手工跑一次 lint/gate/smoke 就会生成 .ui-evidence/，
# 里面带着本机时间戳、cwd、git rev —— 打包时必须排除。
if find "$ROOT" -maxdepth 1 -type d -name ".ui-evidence" 2>/dev/null | grep -q .; then
  bad "kit 根目录有 .ui-evidence/（门禁运行产物）—— 打包前必须清掉"
else
  ok "kit 根目录没有 .ui-evidence/ 残留"
fi

# ------------------------------------- 17. 配色工程化（v3.3）

head_ "17. 配色工程化"

PALETTE="$ROOT/android/scripts/palette.py"
if [ -f "$PALETTE" ] && python3 "$PALETTE" --self-test > "$TMP/palette.log" 2>&1; then
  ok "palette.py 自测通过（seed → 33 角色 + 成对对比度）"
else
  bad "palette.py 缺失或自测未通过"
  tail -10 "$TMP/palette.log" 2>/dev/null
fi
if python3 "$PALETTE" --check "$ROOT/android/designsystem/Personality.kt" > "$TMP/palcheck.log" 2>&1; then
  ok "现有 4 套人格色板的成对对比度全部达标"
else
  bad "现有色板存在不达标的成对对比度"
  grep -E "FAIL" "$TMP/palcheck.log" | head -8
fi

# ------------------------------------- 18. 非视觉质量（v3.3）

head_ "18. 非视觉质量"

QG="$ROOT/android/skills/compose-ui/references/quality-gates.md"
QG_KEYS="状态矩阵 无障碍 性能 平台行为 内容与本地化 少不是目标"
MISSING=""
for k in $QG_KEYS; do
  grep -q "$k" "$QG" 2>/dev/null || MISSING="$MISSING $k"
done
if [ -z "$MISSING" ]; then
  ok "quality-gates.md 覆盖状态/无障碍/性能/平台/内容"
else
  bad "quality-gates.md 缺章节：$MISSING"
fi

if grep -q "先问产品，再问 API" "$ROOT/android/skills/compose-ui/SKILL.md" \
   && grep -q "克制 ≠ 空" "$ROOT/android/skills/compose-ui/SKILL.md"; then
  ok "compose-ui 已区分「API 可用」与「产品该不该用」"
else
  bad "compose-ui 缺产品类型路由或「克制 ≠ 空」约束"
fi

if grep -q "步骤 4 · 列状态矩阵" "$ROOT/android/commands/ui-screen.md" \
   && grep -q "空 / 加载 / 错误" "$ROOT/android/commands/ui-screen.md"; then
  ok "ui-screen 已把状态矩阵和空/加载/错误截图纳入闭环"
else
  bad "ui-screen 没把状态矩阵接进流程"
fi

# lint 的 A11Y 规则必须真的能命中（否则又是一条假绿灯）
A11Y_TMP="$TMP/a11y-fixture"
mkdir -p "$A11Y_TMP"
cat > "$A11Y_TMP/EmptyDesc.kt" <<'KOT'
package fixture
@Composable fun EmptyDesc() {
    Icon(Icons.Default.Add, contentDescription = "")
}
KOT
cat > "$A11Y_TMP/NoDesc.kt" <<'KOT'
package fixture
@Composable fun NoDesc() {
    Icon(Icons.Default.Close, null)
}
KOT
bash "$ROOT/android/scripts/lint-ui.sh" "$A11Y_TMP" --style md3 > "$TMP/a11y.log" 2>&1 || true
if grep -q "contentDescription 是空字符串" "$TMP/a11y.log" \
   && grep -q "没有 contentDescription" "$TMP/a11y.log"; then
  ok "lint 能抓到空 contentDescription 与整文件缺语义"
else
  bad "lint 的 A11Y 规则没有命中测试夹具（假绿灯）"
fi

# ------------------------------------- 19. 主题系统（v3.3）

head_ "19. 主题系统"

THEME="$ROOT/android/designsystem/theme-system.md"
THEME_KEYS="60-30-10 调色板风格 纯黑 表面着色 决策树"
MISSING=""
for k in $THEME_KEYS; do
  grep -q "$k" "$THEME" 2>/dev/null || MISSING="$MISSING $k"
done
if [ -z "$MISSING" ]; then
  ok "theme-system.md 覆盖 60-30-10 / 风格 / 纯黑 / 着色 / 决策树"
else
  bad "theme-system.md 缺内容：$MISSING"
fi

# palette.py 的四种风格与纯黑/着色必须真的能出结果
if OUT="$(python3 "$PALETTE" --preset orange --style vibrant --mode dark --pure-black --emit kotlin 2>/dev/null)" \
   && printf '%s' "$OUT" | grep -q "style vibrant" \
   && printf '%s' "$OUT" | grep -q "pureBlack" \
   && printf '%s' "$OUT" | grep -q "Color(0xFF"; then
  ok "palette.py 支持 style / pure-black / 不透明 ARGB 输出"
else
  bad "palette.py 的 style / pure-black / emit 输出有问题"
fi

# ------------------------------------- 20. Miuix 风格层（试点，v3.3）
#
# Miuix 是第三套风格层，不是 Material 的换皮。
# 这里只验证“结构 + 路由 + lint 真的分开”，不假装验证 Miuix 的运行时行为。

head_ "20. Miuix 风格层（试点）"

MIUIX="$ROOT/android/skills/miuix-ui"
if [ -f "$MIUIX/SKILL.md" ]; then ok "miuix-ui/SKILL.md 存在"; else bad "缺 miuix-ui/SKILL.md"; fi
if [ -f "$MIUIX/references/miuix-mapping.md" ]; then ok "miuix-mapping.md 存在"; else bad "缺 miuix-mapping.md"; fi
if [ -f "$MIUIX/references/MiuixTokens.kt" ]; then ok "MiuixTokens.kt 存在"; else bad "缺 MiuixTokens.kt"; fi
for f in miuix-quality.md miuix-anti-slop.md api-map.md; do
  if [ -f "$MIUIX/references/$f" ]; then ok "miuix references/$f 存在"; else bad "缺 miuix references/$f"; fi
done

for k in "MiuixTheme" "Scaffold" "OverlayBottomSheet" "OverlayDialog" "NavigationBar" "BasicComponent" "MiuixTokens.Spacing"; do
  if grep -qF "$k" "$MIUIX/references/golden-screen.kt" 2>/dev/null; then
    ok "Miuix 黄金样板包含 $k"
  else
    bad "Miuix 黄金样板缺 $k"
  fi
done

for k in "MiuixTheme" "OverlayDialog" "Scaffold" "miuix-icons"; do
  if grep -q "$k" "$MIUIX/references/miuix-mapping.md" 2>/dev/null; then
    ok "Miuix 映射文档覆盖 $k"
  else
    bad "Miuix 映射文档缺 $k"
  fi
done

if grep -q "miuix-ui" "$ROOT/android/skills/compose-ui/SKILL.md"; then
  ok "compose-ui 路由已包含 miuix-ui"
else
  bad "compose-ui 路由没有 miuix-ui —— 新项目仍会被判成 MD3"
fi
if grep -q "Miuix" "$ROOT/android/CLAUDE.md"; then
  ok "CLAUDE.md 已列出 Miuix 风格层"
else
  bad "CLAUDE.md 没有 Miuix 选项"
fi

# lint 行为：纯 Miuix 放行、混入 material3 报错、Overlay 在 Scaffold 外告警、auto 能识别
mkdir -p "$TMP/miuix_ok" "$TMP/miuix_mix" "$TMP/miuix_overlay"
cat > "$TMP/miuix_ok/MiuixOk.kt" <<'EOF'
package fixture
import top.yukonga.miuix.kmp.basic.Scaffold
import top.yukonga.miuix.kmp.basic.Text
import top.yukonga.miuix.kmp.theme.MiuixTheme
@Composable fun MiuixOk() {
    MiuixTheme(colors = lightColorScheme()) {
        Scaffold { Text("x") }
    }
}
EOF
cat > "$TMP/miuix_mix/MiuixMix.kt" <<'EOF'
package fixture
import androidx.compose.material3.Button
import top.yukonga.miuix.kmp.theme.MiuixTheme
@Composable fun MiuixMix() {
    MiuixTheme(colors = lightColorScheme()) {
        Button(onClick = {}) { Text("x") }
    }
}
EOF
cat > "$TMP/miuix_overlay/MiuixOverlay.kt" <<'EOF'
package fixture
import top.yukonga.miuix.kmp.overlay.OverlayDialog
@Composable fun MiuixOverlay() {
    OverlayDialog(show = true, onDismissRequest = {}) { Text("x") }
}
EOF

if bash "$LINT" "$TMP/miuix_ok" --style miuix >/dev/null 2>&1; then
  ok "纯 Miuix 代码能通过 lint（--style miuix）"
else
  bad "纯 Miuix 代码被 lint 误杀"
  bash "$LINT" "$TMP/miuix_ok" --style miuix 2>&1 | grep -E "ERROR" | head -3
fi
if bash "$LINT" "$TMP/miuix_mix" --style miuix >/dev/null 2>&1; then
  bad "Miuix 混入 material3 应报错，但没报错"
else
  ok "Miuix 混入 material3 会被 ERROR 拦下"
fi
out_overlay="$(bash "$LINT" "$TMP/miuix_overlay" --style miuix 2>&1 || true)"
if echo "$out_overlay" | grep -q "OVERLAY"; then
  ok "lint 能提示 Overlay 必须在 Miuix Scaffold 内"
else
  bad "lint 抓不到 Scaffold 外的 Overlay"
fi

mkdir -p "$TMP/miuix_proj/app/src/main/java"
: > "$TMP/miuix_proj/settings.gradle.kts"
cat > "$TMP/miuix_proj/app/src/main/java/M.kt" <<'EOF'
package fixture
import top.yukonga.miuix.kmp.theme.MiuixTheme
@Composable fun M() { MiuixTheme(colors = lightColorScheme()) { Text("x") } }
EOF
det_miuix="$(bash "$LINT" "$TMP/miuix_proj/app/src/main/java" 2>&1 | grep '风格层' || true)"
if echo "$det_miuix" | grep -q "miuix"; then
  ok "lint 自动判定能识别 Miuix 项目"
else
  bad "lint 自动判定把 Miuix 项目判成了别的风格"
  echo "$det_miuix"
fi

# miuix-blur 在 minSdk < 33 时必须告警
mkdir -p "$TMP/miuix_blur/app/src/main/java"
: > "$TMP/miuix_blur/settings.gradle.kts"
cat > "$TMP/miuix_blur/app/build.gradle.kts" <<'EOF'
android { defaultConfig { minSdk = 26 } }
dependencies { implementation("top.yukonga.miuix.kmp:miuix-blur-android:0.9.2") }
EOF
cat > "$TMP/miuix_blur/app/src/main/java/Blur.kt" <<'EOF'
package fixture
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
@Composable fun Blur() { Box(Modifier.blur(8.dp)) }
EOF
out_blur="$(bash "$LINT" "$TMP/miuix_blur/app/src/main/java" --style miuix 2>&1 || true)"
if echo "$out_blur" | grep -q "minSdk=26"; then
  ok "lint 能提示 miuix-blur 与 minSdk<33 的冲突"
else
  bad "lint 没提示 miuix-blur 的 minSdk 风险"
fi

# ------------------------------------- 21. MD3 经典层（v3.4 补强 / v3.5 布局）

head_ "21. MD3 经典层"

MD3DIR="$ROOT/android/skills/md3-ui"
for f in golden-screen.kt composition-recipe.md anti-slop.md theme-recipe.md layout-recipes.md; do
  if [ -f "$MD3DIR/references/$f" ]; then ok "md3 references/$f 存在"; else bad "缺 md3 references/$f"; fi
done
for k in "600" "840" "ListDetailPaneScaffold" "SupportingPaneScaffold" "GridCells.Adaptive" "WindowInsets" "imePadding"; do
  if grep -qF "$k" "$MD3DIR/references/layout-recipes.md" 2>/dev/null; then
    ok "MD3 布局配方包含 $k"
  else
    bad "MD3 布局配方缺 $k"
  fi
done
if grep -q "layout-recipes.md" "$MD3DIR/SKILL.md"; then
  ok "md3-ui/SKILL.md 已指向布局配方"
else
  bad "md3-ui/SKILL.md 没指向布局配方"
fi
if grep -q "widthIn(max = 840.dp)" "$ROOT/android/skills/compose-ui/SKILL.md"; then
  ok "compose-ui 自适应已补最大正文宽度"
else
  bad "compose-ui 自适应缺最大正文宽度"
fi
for k in "ListItem" "NavigationBar" "AlertDialog" "FilterChip" "TopAppBar" "MaterialTheme"; do
  if grep -qF "$k" "$MD3DIR/references/golden-screen.kt" 2>/dev/null; then
    ok "MD3 黄金样板包含 $k"
  else
    bad "MD3 黄金样板缺 $k"
  fi
done
if grep -q "surfaceContainer" "$MD3DIR/references/composition-recipe.md"; then
  ok "MD3 构图配方包含 surfaceContainer 分层"
else
  bad "MD3 构图配方缺 surfaceContainer 分层"
fi
if grep -q "dynamicLightColorScheme" "$MD3DIR/references/theme-recipe.md"; then
  ok "MD3 主题配方包含动态取色写法"
else
  bad "MD3 主题配方缺动态取色写法"
fi
if grep -q "Color.White" "$MD3DIR/references/anti-slop.md"; then
  ok "MD3 反模式覆盖硬编码颜色"
else
  bad "MD3 反模式缺硬编码颜色"
fi
if grep -q "md3-ui/references/golden-screen.kt" "$ROOT/android/commands/ui-screen.md"; then
  ok "ui-screen 已指向 MD3 黄金样板"
else
  bad "ui-screen 没指向 MD3 黄金样板"
fi

mkdir -p "$TMP/md3_ok" "$TMP/md3_expressive" "$TMP/md3_color" "$TMP/md3_miuix"
cat > "$TMP/md3_ok/Md3Ok.kt" <<'EOF'
package fixture
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
@Composable fun Md3Ok() { MaterialTheme { Text("x") } }
EOF
cat > "$TMP/md3_expressive/Md3Expressive.kt" <<'EOF'
package fixture
import androidx.compose.material3.MaterialTheme
@Composable fun Md3Expressive() { MaterialTheme { Text("x", style = MaterialTheme.typography.titleMediumEmphasized) } }
EOF
cat > "$TMP/md3_color/Md3Color.kt" <<'EOF'
package fixture
import androidx.compose.ui.graphics.Color
val bad = Color.White
EOF
cat > "$TMP/md3_miuix/Md3Miuix.kt" <<'EOF'
package fixture
import top.yukonga.miuix.kmp.theme.MiuixTheme
@Composable fun Md3Miuix() { MiuixTheme(colors = lightColorScheme()) { Text("x") } }
EOF

if bash "$LINT" "$TMP/md3_ok" --style md3 >/dev/null 2>&1; then
  ok "纯 MD3 代码能通过 lint（--style md3）"
else
  bad "纯 MD3 代码被 lint 误杀"
  bash "$LINT" "$TMP/md3_ok" --style md3 2>&1 | grep -E "ERROR" | head -3
fi
if bash "$LINT" "$TMP/md3_expressive" --style md3 >/dev/null 2>&1; then
  bad "MD3 混入 Emphasized 应报错，但没报错"
else
  ok "MD3 混入 Emphasized 会被 ERROR 拦下"
fi
out_color="$(bash "$LINT" "$TMP/md3_color" --style md3 2>&1 || true)"
if echo "$out_color" | grep -q "Color.White"; then
  ok "lint 能提示 Color.White 在深色模式的风险"
else
  bad "lint 抓不到 Color.White"
fi
if bash "$LINT" "$TMP/md3_miuix" --style md3 >/dev/null 2>&1; then
  bad "MD3 混入 Miuix 应报错，但没报错"
else
  ok "MD3 混入 Miuix 会被 ERROR 拦下"
fi

# ------------------------------------- 22. 读取成本（v3.6）

head_ "22. 读取成本"

if python3 "$ROOT/scripts/token-audit.py" --check >/tmp/ui-kit-token-audit.log 2>&1; then
  ok "token-audit.py --check 通过（无硬预算超限）"
else
  bad "token-audit.py --check 失败"
  grep -E "FAIL" /tmp/ui-kit-token-audit.log | head -5
fi
if grep -q "12,000" /tmp/ui-kit-token-audit.log && grep -q "MD3 一屏" /tmp/ui-kit-token-audit.log; then
  ok "token-audit 能算出三种典型任务的 12k 上限"
else
  bad "token-audit 没输出任务读取估算"
fi

# ------------------------------------- 23. 按风格层安装（v3.7）
#
# 这一组钉的是"装完即编译不过"：
#   · M3E 的 AppTheme 用了 MotionScheme / MaterialShapes，MD3 项目没有这些 API；
#   · Miuix 项目里出现 MaterialTheme，lint 直接 ERROR；
#   · MiuixTokens.kt 以前从没被装进项目，但黄金样板 import 它。
# 以及安装链路的三个静默行为：命令被覆盖、CLAUDE.md 装错位置、主线模板被跳过。

head_ "23. 按风格层安装"

INSTALL="$ROOT/install.sh"

# 23.1 默认 m3e：全套主题文件
rm -rf "$TMP/p_m3e" && mkdir -p "$TMP/p_m3e"
if (cd "$TMP/p_m3e" && HOME="$TMP/h3" bash "$INSTALL" --project --target mcode --track android >/dev/null 2>&1); then
  _miss=""
  for f in AppTheme.kt Personality.kt Type.kt M3ETokens.kt; do
    [ -f "$TMP/p_m3e/designsystem/$f" ] || _miss="$_miss $f"
  done
  if [ -z "$_miss" ]; then
    ok "m3e 项目装齐 AppTheme / Personality / Type / M3ETokens"
  else
    bad "m3e 项目缺：$_miss"
  fi
else
  bad "m3e --project 安装失败"
fi

# 23.2  MD3：只装 Md3Tokens，不许出现 M3E 主题
rm -rf "$TMP/p_md3" && mkdir -p "$TMP/p_md3/app/src/main/java/com/x/ui"
printf "rootProject.name = \"x\"\n" > "$TMP/p_md3/settings.gradle.kts"
cat > "$TMP/p_md3/app/src/main/java/com/x/ui/Home.kt" <<'KT'
package com.x.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable

@Composable
fun Home() {
    Text("hi", style = MaterialTheme.typography.bodyLarge)
}
KT
if (cd "$TMP/p_md3" && HOME="$TMP/h3" bash "$INSTALL" --project --target mcode --track android --style md3 >/dev/null 2>&1); then
  [ -f "$TMP/p_md3/designsystem/Md3Tokens.kt" ] \
    && ok "md3 项目装了 Md3Tokens.kt" \
    || bad "md3 项目缺 Md3Tokens.kt"
  _bad=""
  for f in AppTheme.kt Personality.kt Type.kt M3ETokens.kt; do
    [ -e "$TMP/p_md3/designsystem/$f" ] && _bad="$_bad $f"
  done
  if [ -z "$_bad" ]; then
    ok "md3 项目没有混入 M3E 主题文件"
  else
    bad "md3 项目混入了 M3E 文件：$_bad（会编译不过）"
  fi
else
  bad "md3 --project 安装失败"
fi

# 关键回归：项目根装了 .skills/ 之后，lint 不能把技能包里的参考代码当项目源码。
# v3.6 的 scan_project 扫整个工程 → md3 项目被 .skills/m3e-ui/golden-screen.kt 判 31 个 ERROR。
if (cd "$TMP/p_md3" && bash scripts/lint-ui.sh app/src/main/java --style md3 >/tmp/ui-kit-md3-lint.log 2>&1); then
  ok "md3 项目 lint 0 ERROR（.skills 参考代码不参与扫描）"
else
  bad "md3 项目被 .skills 里的参考代码误判（lint 退出码非 0）"
  grep -E "ERROR|\.skills" /tmp/ui-kit-md3-lint.log | head -5
fi

# 23.3 Miuix：只装 MiuixTokens，且不含 MaterialTheme
rm -rf "$TMP/p_miuix" && mkdir -p "$TMP/p_miuix/app/src/main/java/com/x/ui"
printf "rootProject.name = \"x\"\n" > "$TMP/p_miuix/settings.gradle.kts"
cat > "$TMP/p_miuix/app/src/main/java/com/x/ui/Home.kt" <<'KT'
package com.x.ui

import androidx.compose.runtime.Composable
import top.yukonga.miuix.kmp.basic.Text

@Composable
fun Home() { Text("hi") }
KT
if (cd "$TMP/p_miuix" && HOME="$TMP/h3" bash "$INSTALL" --project --target mcode --track android --style miuix >/dev/null 2>&1); then
  [ -f "$TMP/p_miuix/designsystem/MiuixTokens.kt" ] \
    && ok "miuix 项目装了 MiuixTokens.kt（黄金样板 import 的就是它）" \
    || bad "miuix 项目缺 MiuixTokens.kt"
  if [ -e "$TMP/p_miuix/designsystem/AppTheme.kt" ] || [ -e "$TMP/p_miuix/designsystem/Md3Tokens.kt" ]; then
    bad "miuix 项目混入了 Material 主题文件"
  else
    ok "miuix 项目没有混入 MaterialTheme 主题文件"
  fi
  if (cd "$TMP/p_miuix" && bash scripts/lint-ui.sh app/src/main/java --style miuix >/dev/null 2>&1); then
    ok "miuix 项目 lint 0 ERROR"
  else
    bad "miuix 项目 lint 有 ERROR"
  fi
else
  bad "miuix --project 安装失败"
fi

# 23.4 从 m3e 换成 md3：旧文件不删，但必须显式警告
_OUT="$(cd "$TMP/p_m3e" && HOME="$TMP/h3" bash "$INSTALL" --project --target mcode --track android --style md3 --force 2>&1 || true)"
if printf '%s' "$_OUT" | grep -q "不属于 md3"; then
  ok "换成 md3 时会提示残留的 M3E 主题文件（只复制不删除）"
else
  bad "换风格层时没有提示残留文件"
fi

# 23.5 命令文件：同名且内容不同 → 先备份再覆盖
rm -rf "$TMP/p_cmd" && mkdir -p "$TMP/p_cmd/.claude/commands"
printf 'my custom flow\n' > "$TMP/p_cmd/.claude/commands/ui-screen.md"
(cd "$TMP/p_cmd" && HOME="$TMP/h3" bash "$INSTALL" --project --target claude --track android >/dev/null 2>&1) || true
if ls "$TMP/p_cmd/.claude/commands/ui-screen.md.bak."* >/dev/null 2>&1; then
  ok "命令文件被覆盖前会备份（不静默丢用户改动）"
else
  bad "命令文件被直接覆盖，没留备份"
fi

# 23.6 CLAUDE.md：写到项目根，both 时用 Android 模板
rm -rf "$TMP/p_both" && mkdir -p "$TMP/p_both"
(cd "$TMP/p_both" && HOME="$TMP/h3" bash "$INSTALL" --project --target mcode --track both >/dev/null 2>&1) || true
if [ -f "$TMP/p_both/CLAUDE.md" ] && grep -q "项目约定（Android）" "$TMP/p_both/CLAUDE.md"; then
  ok "both + project：CLAUDE.md 落在项目根，且是 Android 主线模板"
else
  bad "both + project：CLAUDE.md 没落到项目根 / 不是 Android 模板"
fi
if [ -f "$TMP/p_both/.skills/CLAUDE.md" ] || [ -f "$TMP/p_both/.claude/CLAUDE.md" ]; then
  bad "CLAUDE.md 又被写进了 .skills/.claude（宿主读不到项目约定）"
else
  ok "CLAUDE.md 没有被塞进 skills 目录"
fi

# ------------------------------------- 24. 工具不许假绿（v3.7）

head_ "24. 工具不许假绿"

# 24.1 token-audit：第 13 个文件超硬预算，--check 必须失败。
# v3.6 只判定前 12 个 → 这个夹具能通过，是假绿灯。
FAKE="$TMP/fakekit"
mkdir -p "$FAKE/android/skills/bigskill"
for i in $(seq 1 12); do
  mkdir -p "$FAKE/android/skills/r$i/references"
  python3 -c "print('字'*6000, end='')" > "$FAKE/android/skills/r$i/references/a.md"
done
python3 -c "print('字'*5600, end='')" > "$FAKE/android/skills/bigskill/SKILL.md"
if python3 "$ROOT/scripts/token-audit.py" --root "$FAKE" --check --top 12 >/tmp/ui-kit-audit-fake.log 2>&1; then
  bad "token-audit 漏掉第 13 个超预算文件（又回到只看前 12 个）"
else
  ok "token-audit 判定覆盖全部文件（第 13 个超预算也会 FAIL）"
fi

# 24.2 ui-gate 的复合条件文案方向必须与判定一致
# 静态 grep 会被注释里的“旧文案”骗到，所以直接造一张必须触发病灶的图：
# 顶部留白 10.9% + 内容高度 10.9% + 底部留白 78.1% → 三条件同时满足。
rm -rf "$TMP/gate_msg" && mkdir -p "$TMP/gate_msg"
python3 - "$TMP/gate_msg/void.png" <<'PY'
import sys
from PIL import Image, ImageDraw

img = Image.new("RGB", (411, 915), "white")
d = ImageDraw.Draw(img)
d.rectangle([16, 100, 395, 150], fill=(40, 40, 46))
d.rectangle([16, 170, 260, 200], fill=(90, 90, 100))
img.save(sys.argv[1])
PY
GATE_OUT="$(bash "$GATE" "$TMP/gate_msg" 2>&1 || true)"
if printf '%s' "$GATE_OUT" | grep -q "顶部留白 > 8"; then
  ok "ui-gate 底部留白判据的方向写对了（顶部留白 > 8% 才是病灶）"
else
  bad "ui-gate 把'顶部留白'的方向写反了（> 8% 才判病灶，不是 ≤）"
  printf '%s\n' "$GATE_OUT" | tail -6
fi

# 24.3 README 结构树的第一行必须是当前目录名（v3.6 还写着 v3.4）
# 仓库形态目录不带版本号，比较时把 -vX.Y 后缀两边都剥掉
README_TREE="$(grep -m1 '^ai-ui-arsenal-v' "$ROOT/README.md" | tr -d '/[:space:]')"
TREE_BASE="$(printf '%s' "$README_TREE" | sed 's/-v[0-9][0-9.]*$//')"
DIR_BASE="$(basename "$ROOT" | sed 's/-v[0-9][0-9.]*$//')"
if [ "$TREE_BASE" = "$DIR_BASE" ]; then
  ok "README 结构树顶层目录 = $README_TREE"
else
  bad "README 结构树顶层目录是 '$README_TREE'，与目录名不一致"
fi

# 25. 产品 / 模式 / 运行时三层（v3.8 新增）
# 视觉规范再严，也救不了"不该有的功能"和"跑不起来"。
for sk in product-ia ui-patterns runtime-verify; do
  if [ -f "$ROOT/android/skills/$sk/SKILL.md" ]; then
    ok "android/skills/$sk/SKILL.md 存在"
  else
    bad "缺 android/skills/$sk/SKILL.md（v3.8 的三层之一）"
  fi
done

PIA="$ROOT/android/skills/product-ia/SKILL.md"
if grep -q "功能准入三问" "$PIA" && grep -q "入口表" "$PIA" && grep -q "点击语义" "$PIA"; then
  ok "product-ia 含功能三问 / 入口表 / 点击语义"
else
  bad "product-ia 缺三张表之一（三问 / 入口 / 点击语义）"
fi
if grep -q "设置页只放配置" "$PIA" && grep -q "单击文件 ≠ 下载" "$PIA"; then
  ok "product-ia 写清了设置页边界与单击语义"
else
  bad "product-ia 缺'设置页只放配置'或'单击文件≠下载'"
fi

PAT="$ROOT/android/skills/ui-patterns/SKILL.md"
if grep -q "72dp" "$PAT" && grep -q "56dp" "$PAT" && grep -q "44dp" "$PAT"; then
  ok "ui-patterns 给了三档密度（72 / 56 / 44）"
else
  bad "ui-patterns 缺密度三档数值"
fi
if grep -q "fade through" "$PAT" && grep -q "shared axis" "$PAT"; then
  ok "ui-patterns 给了转场选型（fade through / shared axis）"
else
  bad "ui-patterns 缺转场选型表"
fi

RV="$ROOT/android/skills/runtime-verify/SKILL.md"
if grep -q "405" "$RV" && grep -q "系统浏览器" "$RV"; then
  ok "runtime-verify 写清了 405 判据与浏览器直开"
else
  bad "runtime-verify 缺 405 判据或系统浏览器直测"
fi
if grep -q "ΔHue" "$RV"; then
  ok "runtime-verify 给了动态取色的可量化判据"
else
  bad "runtime-verify 缺动态取色验收判据"
fi

SMOKE="$ROOT/android/scripts/smoke.sh"
if [ -f "$SMOKE" ] && [ -x "$SMOKE" ]; then
  ok "android/scripts/smoke.sh 存在且可执行"
else
  bad "缺 android/scripts/smoke.sh 或没有执行位"
fi
if [ -f "$SMOKE" ]; then
  if bash "$SMOKE" --help >/dev/null 2>&1; then
    ok "smoke.sh --help 正常退出"
  else
    bad "smoke.sh --help 退出码非 0"
  fi
  if bash "$SMOKE" --base http://127.0.0.1:5999 --timeout 1 >/dev/null 2>&1; then
    bad "smoke.sh 对未监听端口返回 0（应该判失败）"
  else
    ok "smoke.sh 对未监听端口判失败（退出码非 0）"
  fi
fi

if grep -q "一能力一入口" "$ROOT/android/CLAUDE.md" && grep -q "单击文件" "$ROOT/android/CLAUDE.md"; then
  ok "CLAUDE.md 硬性规则含一能力一入口与单击语义"
else
  bad "CLAUDE.md 缺一能力一入口 / 单击语义"
fi
if grep -q "product-ia" "$ROOT/android/CLAUDE.md" && grep -q "runtime-verify" "$ROOT/android/CLAUDE.md"; then
  ok "CLAUDE.md 读取顺序接了 product-ia 与 runtime-verify"
else
  bad "CLAUDE.md 读取顺序没接新两层"
fi

if grep -q "0. 产品与入口" "$ROOT/android/commands/android-ui-check.md" \
   && grep -q "运行时" "$ROOT/android/commands/android-ui-check.md"; then
  ok "android-ui-check 先查产品入口、再查运行时"
else
  bad "android-ui-check 缺产品入口 / 运行时章节"
fi
if grep -q "步骤 0 · 三张表" "$ROOT/android/commands/ui-screen.md" \
   && grep -q "真机跑一遍" "$ROOT/android/commands/ui-screen.md"; then
  ok "ui-screen 从三张表开始、以真机跑收尾"
else
  bad "ui-screen 缺三张表前置或真机验收"
fi

# 26. 执行留痕（v3.9）
# 主题：规则写了 ≠ 跑了，跑了 ≠ 能证明。
# v3.8 的 9 个 Android 技能全部缺 frontmatter 闭合 ---，宿主会静默跳过；
# 命令文件被装到 .skills/commands（宿主不读），/ui-screen 从来没生效过。
# 这两类问题都不产生报错，只产生"AI 不听话"的错觉。

# _evidence.sh 是被 source 的库，不需要执行位；另两个是入口，必须有
if [ -f "$ROOT/android/scripts/_evidence.sh" ]; then
  ok "android/scripts/_evidence.sh 存在（留痕库）"
else
  bad "缺 android/scripts/_evidence.sh"
fi
for f in doctor.sh audit-claims.sh; do
  if [ -x "$ROOT/android/scripts/$f" ]; then
    ok "android/scripts/$f 存在且可执行"
  else
    bad "缺 android/scripts/$f 或没有执行位"
  fi
done

FM_BAD=0
NM_BAD=0
for d in "$ROOT"/android/skills/*/; do
  n="$(basename "$d")"
  f="$d/SKILL.md"
  if [ ! -f "$f" ]; then
    bad "缺 android/skills/$n/SKILL.md"
    FM_BAD=$((FM_BAD + 1))
    continue
  fi
  if [ "$(head -1 "$f")" != "---" ]; then
    bad "$n/SKILL.md 没有以 --- 开头"
    FM_BAD=$((FM_BAD + 1))
  elif ! sed -n '2,40p' "$f" | grep -qx -- '---'; then
    bad "$n/SKILL.md frontmatter 未闭合（宿主解析失败 → 技能静默不加载）"
    FM_BAD=$((FM_BAD + 1))
  fi
  got="$(sed -n '2,12s/^name:[[:space:]]*//p' "$f" | head -1 | tr -d '"'"'"'')"
  if [ "$got" != "$n" ]; then
    bad "$n/SKILL.md 的 name=$got 与目录名不一致"
    NM_BAD=$((NM_BAD + 1))
  fi
done
[ "$FM_BAD" -eq 0 ] && ok "Android 技能的 frontmatter 全部闭合"
[ "$NM_BAD" -eq 0 ] && ok "Android 技能的 name 全部与目录名一致"

# core / web 也要闭合（这三层用的是同一套宿主）
OTHER_BAD=0
for f in "$ROOT"/core/skills/*/SKILL.md "$ROOT"/web/skills/*/SKILL.md; do
  [ -f "$f" ] || continue
  if [ "$(head -1 "$f")" != "---" ] || ! sed -n '2,40p' "$f" | grep -qx -- '---'; then
    bad "$(basename "$(dirname "$f")")/SKILL.md frontmatter 未闭合"
    OTHER_BAD=$((OTHER_BAD + 1))
  fi
done
[ "$OTHER_BAD" -eq 0 ] && ok "core / web 技能的 frontmatter 也全部闭合"

# 门禁必须真的会留痕（source 了但没调用 = 白接）
for f in lint-ui.sh ui-gate.sh smoke.sh; do
  if grep -q '_evidence.sh' "$ROOT/android/scripts/$f" && grep -q 'evidence_record' "$ROOT/android/scripts/$f"; then
    ok "$f 接了留痕（source + evidence_record）"
  else
    bad "$f 没接留痕 → 它的'通过'无法被核验"
  fi
done

# 实跑一遍 lint，确认留痕真的落盘（不是只有函数定义）
T26="$TMP/v39"
mkdir -p "$T26/app/src/main/java" "$T26/scripts" "$T26/emptyhome"
echo "rootProject.name='t26'" > "$T26/settings.gradle.kts"
printf 'package a\n' > "$T26/app/src/main/java/A.kt"
cp "$ROOT"/android/scripts/lint-ui.sh "$ROOT"/android/scripts/_evidence.sh \
   "$ROOT"/android/scripts/audit-claims.sh "$ROOT"/android/scripts/doctor.sh "$T26/scripts/" 2>/dev/null
( cd "$T26" && EVIDENCE_ROOT="$T26" bash scripts/lint-ui.sh app/src/main/java --style md3 >/dev/null 2>&1 )
if ls "$T26"/.ui-evidence/lint-ui-*.json >/dev/null 2>&1; then
  ok "lint-ui 实跑后写出了 .ui-evidence 记录"
else
  bad "lint-ui 跑完没有留痕（audit-claims 会把所有'通过'判成无证据）"
fi

printf -- '- lint ERROR 0\n' > "$T26/r_ok.md"
if ( cd "$T26" && bash scripts/audit-claims.sh r_ok.md >/dev/null 2>&1 ); then
  ok "audit-claims 认可有留痕的声称"
else
  bad "audit-claims 把有留痕的声称误判成无证据"
fi

printf -- '- ui-gate 退出码 0\n' > "$T26/r_bad.md"
if ( cd "$T26" && bash scripts/audit-claims.sh r_bad.md >/dev/null 2>&1 ); then
  bad "audit-claims 放过了没有留痕的声称"
else
  ok "audit-claims 抓住没有留痕的声称"
fi

printf -- '- ui-gate 退出码 0\n- 转场录屏：未验证\n' > "$T26/r_honest.md"
if ( cd "$T26" && bash scripts/audit-claims.sh r_honest.md >/dev/null 2>&1 ); then
  bad "audit-claims 把'未验证'也算进去了（诚实声明不该被判失败）"
else
  ok "audit-claims 不会因为写了'未验证'就放行前面的假声称"
fi

# doctor：空环境必须判失败，否则它就是摆设
if ( cd "$T26" && bash scripts/doctor.sh --project "$T26" --home "$T26/emptyhome" >/dev/null 2>&1 ); then
  bad "doctor 对'什么都没装'的环境返回 0（应该判看不到）"
else
  ok "doctor 对空环境判失败（说明它真在查位置）"
fi

grep -q "没有证据就等于没做" "$ROOT/android/CLAUDE.md" \
  && ok "CLAUDE.md 有交付纪律章节" \
  || bad "CLAUDE.md 缺交付纪律（没有证据就等于没做）"
grep -q "audit-claims.sh" "$ROOT/android/commands/ui-screen.md" \
  && ok "ui-screen 输出模板要求跑 audit-claims" \
  || bad "ui-screen 没要求核验自己的交付报告"
grep -q 'COMMANDS_DIR="$(dirname "$BASE")/commands"' "$ROOT/install.sh" \
  && ok "mcode 命令装到项目根 commands/（不是 .skills/commands）" \
  || bad "mcode 命令又装回 .skills/commands 了（宿主不读）"

# ------------------------------------- 27. 信息架构检查（v3.9.2）

head_ "27. 信息架构检查"

IA_SH="$ROOT/android/scripts/lint-ia.sh"
IA_PY="$ROOT/android/scripts/ia_check.py"

if [ -f "$IA_SH" ] && [ -x "$IA_SH" ] && [ -f "$IA_PY" ]; then
  ok "lint-ia.sh 与 ia_check.py 在位"
else
  bad "缺 lint-ia.sh / ia_check.py，或没有执行位 —— 结构层仍然零机器检查"
fi

# 夹具：一个项目把五类问题全犯一遍
IA_DIRTY="$TMP/ia-dirty"
mkdir -p "$IA_DIRTY/app/src/main/java/demo"
cat > "$IA_DIRTY/app/src/main/java/demo/Nav.kt" <<'KOT'
package demo
@Composable
fun AppNav(nav: NavHostController) {
    NavHost(navController = nav, startDestination = "files") {
        composable("files") { FileListScreen(nav) }
        composable("storage") { FileListScreen(nav) }
        composable("settings") { SettingsScreen(nav) }
        composable("about") { AboutScreen() }
        composable("detail") { DetailScreen(nav) }
        composable("sub") { SubScreen(nav) }
        composable("deeper") { DeepScreen() }
        composable("picker") { PickerScreen() }
    }
}
KOT
cat > "$IA_DIRTY/app/src/main/java/demo/Screens.kt" <<'KOT'
package demo
@Composable
fun MainScreen(nav: NavHostController) {
    NavigationBar {
        NavigationBarItem(onClick = { nav.navigate("files") }, icon = {})
        NavigationBarItem(onClick = { nav.navigate("settings") }, icon = {})
    }
}
@Composable
fun FileListScreen(nav: NavHostController) {
    // 注释里写 download(file) 不该被当成调用
    ListItem(modifier = Modifier.clickable { vm.download(file) })
    Button(onClick = { nav.navigate("detail") }) { Text("详情") }
}
@Composable
fun SettingsScreen(nav: NavHostController) {
    ListItem(modifier = Modifier.clickable { nav.navigate("storage") })
}
@Composable
fun AboutScreen() { Text("关于") }
@Composable
fun DetailScreen(nav: NavHostController) { Button(onClick = { nav.navigate("sub") }) {} }
@Composable
fun SubScreen(nav: NavHostController) { Button(onClick = { nav.navigate("deeper") }) {} }
@Composable
fun DeepScreen() {}
@Composable
fun PickerScreen() {}
KOT

IA_OUT="$(python3 "$IA_PY" "$IA_DIRTY/app/src/main/java" --no-color 2>&1 || true)"
for code in IA-1 IA-2 IA-3 IA-4 IA-5; do
  if printf '%s\n' "$IA_OUT" | grep -q "\[$code\]"; then
    ok "lint-ia 抓得住 $code"
  else
    bad "lint-ia 漏了 $code —— 这条规则等于没写"
  fi
done

# 同一屏挂两个路由必须判 ERROR（不是 WARN），否则 CI 拦不住
if printf '%s\n' "$IA_OUT" | grep -q 'ERROR \[IA-1\]'; then
  ok "IA-1 页面重复判 ERROR（能挡住交付）"
else
  bad "IA-1 只判了 WARN —— 页面重复是可交付的结构硬伤"
fi

# 负例：干净项目必须零报错，否则这工具只会骂人
IA_CLEAN="$TMP/ia-clean"
mkdir -p "$IA_CLEAN/app/src/main/java/demo"
cat > "$IA_CLEAN/app/src/main/java/demo/Nav.kt" <<'KOT'
package demo
@Composable
fun AppNav(nav: NavHostController) {
    NavHost(navController = nav, startDestination = "files") {
        composable("files") { FileListScreen(nav) }
        composable("settings") { SettingsScreen(nav) }
        composable("about") { AboutScreen() }
    }
}
KOT
cat > "$IA_CLEAN/app/src/main/java/demo/Screens.kt" <<'KOT'
package demo
@Composable
fun MainScreen(nav: NavHostController) {
    NavigationBar {
        NavigationBarItem(onClick = { nav.navigate("files") }, icon = {})
        NavigationBarItem(onClick = { nav.navigate("settings") }, icon = {})
    }
}
@Composable
fun FileListScreen(nav: NavHostController) {
    val hint = "这里显示 download 按钮"
    ListItem(modifier = Modifier.clickable { nav.navigate("detail") })
}
@Composable
fun SettingsScreen(nav: NavHostController) {
    ListItem(modifier = Modifier.clickable { nav.navigate("about") })
}
@Composable
fun AboutScreen() { Text("v1") }
@Composable
fun DetailScreen(nav: NavHostController) {
    Button(onClick = { vm.download(file) }) { Text("下载") }
}
KOT

if python3 "$IA_PY" "$IA_CLEAN/app/src/main/java" --no-color >/dev/null 2>&1; then
  ok "干净项目零误报（含注释与字符串里的 download、Button 的 onClick）"
else
  bad "干净项目被误报了 —— 误报一次，用户就会永久加 --skip-gate"
fi

# 没有 NavHost 的项目要跳过而不是报错
IA_NONE="$TMP/ia-none"
mkdir -p "$IA_NONE/app/src/main/java/x"
printf 'package x\n\n@Composable\nfun A() { Text("hi") }\n' > "$IA_NONE/app/src/main/java/x/A.kt"
if python3 "$IA_PY" "$IA_NONE/app/src/main/java" --no-color >/dev/null 2>&1; then
  ok "无 NavHost 的单页工程直接跳过（不误伤）"
else
  bad "无 NavHost 的工程被判失败 —— 会把不用 Navigation 的项目全拦下"
fi

# 留痕：跑一次要能在 .ui-evidence 里查到 lint-ia
if ( cd "$IA_CLEAN" && EVIDENCE_ROOT="$IA_CLEAN" bash "$IA_SH" app/src/main/java >/dev/null 2>&1 || true )
then
  if ls "$IA_CLEAN"/.ui-evidence/lint-ia-*.json >/dev/null 2>&1; then
    ok "lint-ia 跑完写出了 .ui-evidence 记录"
  else
    bad "lint-ia 不留痕 → 报告里说「结构干净」无法核验"
  fi
fi

grep -q '_evidence.sh' "$IA_SH" && grep -q 'evidence_record' "$IA_SH" \
  && ok "lint-ia.sh 接了留痕（source + evidence_record）" \
  || bad "lint-ia.sh 没接留痕"

# audit-claims 必须认 lint-ia 的证据，且不能被 lint-ui 的规则抢走
printf -- '- lint-ia ERROR 0\n' > "$IA_CLEAN/r.md"
if ( cd "$IA_CLEAN" && bash "$ROOT/android/scripts/audit-claims.sh" r.md 2>&1 | grep -q 'gate=lint-ia' ); then
  ok "audit-claims 按 lint-ia 归档（没被 lint-ui 抢走）"
else
  bad "audit-claims 把 lint-ia 的声称算到 lint-ui 头上"
fi

head_ "28. 信息架构文档"

grep -q 'lint-ia' "$ROOT/android/CLAUDE.md" \
  && ok "CLAUDE.md 提到了 lint-ia" \
  || bad "CLAUDE.md 没提 lint-ia —— AI 不会主动跑它"
grep -q 'lint-ia' "$ROOT/android/commands/ui-screen.md" \
  && ok "ui-screen 流程里接了 lint-ia" \
  || bad "ui-screen 没接 lint-ia，做界面时结构检查不会被触发"
grep -q 'IA-1' "$ROOT/android/skills/product-ia/SKILL.md" \
  && ok "product-ia 写明了 IA 编号与判据的对应" \
  || bad "product-ia 没把规则编号接到 lint-ia 上"
grep -q 'lint-ia.sh' "$ROOT/android/scripts/doctor.sh" \
  && ok "doctor 体检会查 lint-ia 装没装" \
  || bad "doctor 的脚本清单里没有 lint-ia —— 掉了也查不出来"
grep -q 'lint-ia.sh' "$ROOT/install.sh" \
  && ok "install.sh 会装 lint-ia" \
  || bad "install.sh 不装 lint-ia（用户装完还是零结构检查）"

# ------------------------------------- 29. 改造证明（v3.9.3）

head_ "29. 改造证明"

SC="$ROOT/android/scripts/style-check.sh"
SCPY="$ROOT/android/scripts/style_check.py"

if [ -f "$SC" ] && [ -x "$SC" ] && [ -f "$SCPY" ]; then
  ok "style-check.sh 与 style_check.py 在位"
else
  bad "缺 style-check.sh / style_check.py，或没有执行位 —— 「改没改」仍然只能靠嘴说"
fi

ST="$TMP/style"
mkdir -p "$ST"
# verify-kit 顶层把 EVIDENCE_ROOT 指向 sink（防止自检污染包目录）。
# 本节要验证「留痕里写了什么」，所以改回夹具目录。
export EVIDENCE_ROOT="$ST"
python3 - "$ST" <<'PYFIX'
import sys
from PIL import Image, ImageDraw
root = sys.argv[1]

def base(bg=(250, 250, 250), shift=0, bar=(228, 230, 236)):
    im = Image.new("RGB", (200, 400), bg)
    d = ImageDraw.Draw(im)
    for i in range(5):
        y = 60 + shift + i * 44
        d.rounded_rectangle((16, y, 184, y + 26), radius=8, fill=bar)
    return im

import os
for name in ("base", "same", "full", "local", "miss"):
    os.makedirs(os.path.join(root, name), exist_ok=True)

base().save(f"{root}/base/home.png")
base().save(f"{root}/base/list.png")
base().save(f"{root}/same/home.png")
base().save(f"{root}/same/list.png")

full = base(bg=(254, 247, 255), shift=24, bar=(72, 60, 110))
full.save(f"{root}/full/home.png")
full.save(f"{root}/full/list.png")

loc = base()
d = ImageDraw.Draw(loc)
d.rounded_rectangle((40, 356, 160, 392), radius=18, fill=(220, 215, 240))
loc.save(f"{root}/local/home.png")
loc.save(f"{root}/local/list.png")

base().save(f"{root}/miss/home.png")          # list.png 故意不给
PYFIX

# v3.9.4：style-check 无条件统计签名，缺源码直接判「无法证明」。
# 这一节测的是像素判定，所以夹具必须带一份 5 类签名齐全的源码。
mkdir -p "$ST/app/src/main/java"
cat > "$ST/app/src/main/java/Ui.kt" <<'KOT'
@Composable
fun Ui() {
    MaterialTheme(motionScheme = MotionScheme.expressive()) { }
    val s = MaterialShapes.Cookie9Sided.toShape()
    ButtonGroup { ToggleButton(checked = true, onCheckedChange = {}) { } }
    Text("x", style = MaterialTheme.typography.headlineLargeEmphasized, shape = s)
    Box(Modifier.clip(RoundedCornerShape(28.dp)))
}
KOT

run_sc() {  # run_sc <before> <after> [额外参数...]
  local b="$1"; local a="$2"; shift 2
  ( cd "$ST" && bash "$SC" --before "$b" --after "$a" --no-color \
      --src app/src/main/java "$@" > out.txt 2>&1 )
}

if run_sc base same; then
  bad "两张图逐像素相同却判通过 —— 这个门禁拦不住假改造"
else
  if grep -q 'IDENTICAL' "$ST/out.txt"; then
    ok "同图比对判 IDENTICAL 并失败"
  else
    bad "同图比对失败了，但没报 IDENTICAL（用户看不懂为什么失败）"
  fi
fi

if run_sc base full; then
  ok "整屏重排判通过"
else
  bad "整屏重排被误判失败 —— 这会逼用户加 --skip-gate"
  tail -6 "$ST/out.txt"
fi

run_sc base local; RC=$?
if [ "$RC" = "1" ] && grep -q 'LOCAL' "$ST/out.txt"; then
  ok "只改底部一条判 LOCAL（退出码 1）"
else
  bad "只改局部没有被识别（退出码 $RC）—— 只加个导航栏就能过"
fi

run_sc base miss; RC=$?
if [ "$RC" = "3" ] && grep -q '缺少改造后截图' "$ST/out.txt"; then
  ok "改造后缺图判失败（没重拍 = 没改）"
else
  bad "缺图仍判通过（退出码 $RC）—— 少拍几屏就能糊过去"
fi

# M3E 签名：只有主题层 = 只换了套色
M3="$TMP/m3e"
mkdir -p "$M3/theme/ui" "$M3/full/ui"
printf 'package ui\nval s = MotionScheme.expressive()\n' > "$M3/theme/Theme.kt"
printf 'package ui\n@Composable\nfun Home() { Text("x") }\n' > "$M3/theme/ui/Home.kt"
cp "$M3/theme/Theme.kt" "$M3/full/Theme.kt"
cat > "$M3/full/ui/Home.kt" <<'KOT'
package ui

@Composable
fun Home() {
    val shape = MaterialShapes.Cookie9Sided.toShape()
    ButtonGroup { ToggleButton(checked = true, onCheckedChange = {}) {} }
    Text("x", style = MaterialTheme.typography.headlineLargeEmphasized)
    Box(Modifier.clip(RoundedCornerShape(28.dp)))
}
KOT

run_sc base full --style m3e --src "$M3/theme" --require-style; RC=$?
if [ "$RC" = "3" ] && grep -q '1/5' "$ST/out.txt"; then
  ok "只有主题层签名判失败（1/5 类）"
else
  bad "只有 MotionScheme 也放行（退出码 $RC）—— 这就是「换套色冒充 M3E」"
fi

run_sc base full --style m3e --src "$M3/full" --require-style; RC=$?
if [ "$RC" = "0" ] && grep -q '5/5' "$ST/out.txt"; then
  ok "签名齐全时放行（5/5 类）"
else
  bad "签名齐全的样例被误判（退出码 $RC）"
fi

# 留痕必须带类别数，否则 audit-claims 无法判断是改造还是换色
if grep -q '"categories": "5"' "$ST"/.ui-evidence/style-check-*.json 2>/dev/null; then
  ok "留痕记录了风格签名类别（categories=5）"
else
  bad "留痕里没有 categories —— 核验时无法区分改造与换色"
fi

# ---------------- Linear 层（v3.9.6） ----------------
LIN="$TMP/linear"
mkdir -p "$LIN/full/ui" "$LIN/anti/ui" "$LIN/color/ui"

cat > "$LIN/full/Theme.kt" <<'KOT'
package ui
val canvas = Color(0xFF08090A)
val panel = Color(0xFF0F1011)
val indigo = Color(0xFF5E6AD2)
val hairline = Color.White.copy(alpha = 0.06f)
KOT
cat > "$LIN/full/ui/Home.kt" <<'KOT'
package ui
@Composable
fun Home() {
    Surface(color = panel, border = BorderStroke(1.dp, hairline)) {
        Text("x", fontWeight = FontWeight(510), letterSpacing = (-0.01).em)
        Box(Modifier.clip(RoundedCornerShape(8.dp)))
    }
}
KOT

cp "$LIN/full/Theme.kt" "$LIN/anti/Theme.kt"
cat > "$LIN/anti/ui/Home.kt" <<'KOT'
package ui
@Composable
fun Home() {
    Surface(tonalElevation = 3.dp, border = BorderStroke(1.dp, hairline)) { }
    Text("x", fontWeight = FontWeight(510))
    Box(Modifier.clip(RoundedCornerShape(8.dp)))
}
KOT

# 只把画布改黑：没有靛蓝、没有描边——这是最典型的「假 Linear」
printf 'package ui\nval canvas = Color(0xFF08090A)\n' > "$LIN/color/Theme.kt"
printf 'package ui\n@Composable\nfun Home() { Text("x") }\n' > "$LIN/color/ui/Home.kt"

run_sc base full --style linear --src "$LIN/full"; RC=$?
if [ "$RC" = "0" ] && grep -q '5/5' "$ST/out.txt"; then
  ok "Linear 五类签名齐全时放行（5/5）"
else
  bad "Linear 层的正确写法被误判（退出码 $RC）"
  tail -6 "$ST/out.txt"
fi

run_sc base full --style linear --src "$LIN/anti"; RC=$?
if [ "$RC" = "3" ] && grep -q '反签名' "$ST/out.txt"; then
  ok "Linear 反签名（tonalElevation）直接判失败"
else
  bad "Linear 层放过了 elevation（退出码 $RC）—— 投影一进来就不是这层了"
fi

run_sc base full --style linear --src "$LIN/color"; RC=$?
if [ "$RC" = "3" ] && grep -q '1/5' "$ST/out.txt"; then
  ok "只换近黑底色的「假 Linear」判失败（1/5 类）"
else
  bad "只把背景改黑就能过 Linear 判定（退出码 $RC）"
fi

# lint-ui 的 linear 规则：elevation 必须 ERROR，合法圆角不能误伤
LT="$TMP/linear-lint"
mkdir -p "$LT/ok"
cat > "$LT/Bad.kt" <<'KOT'
package ui
@Composable
fun Bad() { Surface(tonalElevation = 3.dp) { Text("x") } }
KOT
cat > "$LT/ok/Good.kt" <<'KOT'
package ui
@Composable
fun Good() { Surface(shape = RoundedCornerShape(8.dp)) { Text("x") } }
KOT

if bash "$ROOT/android/scripts/lint-ui.sh" "$LT" --style linear > "$TMP/ll.txt" 2>&1; then
  bad "lint-ui --style linear 放过了 elevation"
else
  grep -q 'ELEV' "$TMP/ll.txt" \
    && ok "lint-ui linear 层把 elevation 判 ERROR" \
    || bad "lint-ui 报了错，但不是 ELEV（用户不知道改哪）"
fi

if bash "$ROOT/android/scripts/lint-ui.sh" "$LT/ok" --style linear > "$TMP/ll2.txt" 2>&1; then
  ok "lint-ui linear 层不误伤 8dp 圆角"
else
  bad "lint-ui linear 层把合法写法判 ERROR（会逼人关掉门禁）"
  sed 's/\x1b\[[0-9;]*m//g' "$TMP/ll2.txt" | grep ERROR | head -3
fi

# audit-claims 必须能拆穿「改造完成」但没跑 style-check 的报告
mkdir -p "$TMP/ac-nodata" "$TMP/ac-ok/app/src/main/java"
printf '本次改造完成，全部页面已按 M3E 重做。\n' > "$TMP/ac-nodata/r.md"
printf '本次改造完成，全部页面已按 M3E 重做。\n' > "$TMP/ac-ok/r.md"
cp -r "$ST/base" "$TMP/ac-ok/before"
cp -r "$ST/full" "$TMP/ac-ok/after"
# v3.9.4：style-check 现在无条件统计签名，缺源码就判「无法证明」。
# 这个用例要测的是「有合格留痕时 audit 认不认」，所以夹具必须给一份 5 类签名齐全的源码。
cat > "$TMP/ac-ok/app/src/main/java/Ui.kt" <<'KOT'
@Composable
fun Ui() {
    MaterialTheme(motionScheme = MotionScheme.expressive()) { }
    val s = MaterialShapes.Cookie9Sided.toShape()
    ButtonGroup { ToggleButton(checked = true, onCheckedChange = {}) { } }
    Text("x", style = MaterialTheme.typography.headlineLargeEmphasized, shape = s)
    Box(Modifier.clip(RoundedCornerShape(28.dp)))
}
KOT
# 注意 pipefail：audit-claims 对「无证据」本来就要 exit 1，
# 不能直接 `... | grep -q`，否则管道状态被 exit 1 带偏，永远进不了 then。
AC_OUT="$( cd "$TMP/ac-nodata" && bash "$ROOT/android/scripts/audit-claims.sh" r.md 2>&1 || true )"
if printf '%s\n' "$AC_OUT" | grep -q '无留痕'; then
  ok "audit-claims 拆穿没有留痕的「改造完成」"
else
  bad "报告写「改造完成」不跑 style-check 也能过 —— 这就是上一版发生的事"
fi
if ( cd "$TMP/ac-ok" && EVIDENCE_ROOT="$TMP/ac-ok" bash "$SC" --before before --after after >/dev/null 2>&1 \
     && bash "$ROOT/android/scripts/audit-claims.sh" r.md 2>&1 | grep -q '留痕对得上' ); then
  ok "audit-claims 认可 style-check 的留痕"
else
  bad "有 style-check 留痕，audit-claims 却不认"
fi

head_ "30. 改造流程文档"

[ -f "$ROOT/android/commands/ui-restyle.md" ] \
  && ok "ui-restyle 命令在位" \
  || bad "没有 ui-restyle —— 改造任务只能套 ui-screen，没人拍基线"

grep -q 'style-check' "$ROOT/android/commands/ui-restyle.md" \
  && ok "ui-restyle 用 style-check 收尾" \
  || bad "ui-restyle 不要求像素证明"

grep -q '56 × 32' "$ROOT/android/skills/ui-patterns/SKILL.md" \
  && ok "ui-patterns 写明了 56×32 指示器" \
  || bad "ui-patterns 缺指示器尺寸 —— 导航栏还会做成 85×46"

grep -q '不画阴影' "$ROOT/android/skills/ui-patterns/SKILL.md" \
  && ok "ui-patterns 写明导航栏不画阴影" \
  || bad "ui-patterns 没写阴影规则"

grep -q 'style-check' "$ROOT/android/CLAUDE.md" \
  && ok "CLAUDE.md 交付前要求 style-check" \
  || bad "CLAUDE.md 没提 style-check，AI 改造完不会自证"

grep -q 'style-check.sh' "$ROOT/android/scripts/doctor.sh" \
  && ok "doctor 会查 style-check 装没装" \
  || bad "doctor 不查 style-check"

grep -q 'style-check.sh' "$ROOT/install.sh" \
  && ok "install.sh 会装 style-check" \
  || bad "install.sh 不装 style-check"

# ---------------------------------------------------------------- 31. 门禁绕过回归（v3.9.4）

head_ "31. 门禁绕过回归（v3.9.4 起）"

# 这一节测的不是「规则在不在」，而是「门禁能不能被骗过」。
# 上一版 303 项全绿，同时有 17 个洞能被假交付穿过 —— 就是因为缺这一层。
# v3.9.5 又补了一条：空白截图冒充「已渲染」。
if [ ! -f "$ROOT/scripts/attack-suite.sh" ]; then
  bad "缺 attack-suite.sh —— 门禁被绕过时没人发现"
else
  AS_LOG="$TMP/attack-suite.log"
  if bash "$ROOT/scripts/attack-suite.sh" > "$AS_LOG" 2>&1; then
    ok "20 类绕过攻击全部被挡住"
  else
    bad "有攻击漏网 —— 门禁还能被骗过"
    grep 'FAIL' "$AS_LOG" | head -6 | sed 's/^/       /'
  fi
  grep -q 'PASS: 21' "$AS_LOG" \
    && ok "红队用例数量完整（21 条）" \
    || bad "红队用例数不对（被删了几条？）"
fi

# ---------------------------------------------------------------- 32. 色彩预算与正样本（v3.9.7）

head_ "32. 色彩预算与外部正样本（v3.9.7）"

# 这一节测两件事：
#   ① 「彩色要举证」这条新判据真的会拦人，而不是又一个 WARN；
#   ② 收录的外部仓库和可运行样本真的在包里，不是 README 里的一句承诺。

CB="$ROOT/templates/reference/CASEBOOK.md"
if [ -f "$CB" ]; then
  ok "外部正样本库存在（CASEBOOK.md）"
else
  bad "缺 CASEBOOK.md —— 收录的仓库地址无处可查"
fi
grep -q 'github.com/guanmo-ai/ui-moments' "$CB" 2>/dev/null \
  && ok "CASEBOOK 收录了 UI Moments 仓库地址" \
  || bad "CASEBOOK 没收录 UI Moments 地址"
grep -q 'MIT' "$CB" 2>/dev/null \
  && ok "CASEBOOK 标注了许可（MIT）" \
  || bad "CASEBOOK 没标许可 —— 别人会直接照抄"
grep -q '不能搬' "$CB" 2>/dev/null \
  && ok "CASEBOOK 写明了不可移植的部分" \
  || bad "CASEBOOK 只写能抄什么，没写不能抄什么"

UI8="$ROOT/android/skills/ui-patterns/SKILL.md"
grep -q '动词短语' "$UI8" 2>/dev/null \
  && ok "ui-patterns §8 有 caption 范式（名词 + 动词短语）" \
  || bad "§8 缺 caption 范式"
grep -q 'CASEBOOK' "$UI8" 2>/dev/null \
  && ok "§8 引用了 CASEBOOK（不是孤立文档）" \
  || bad "§8 没引用 CASEBOOK —— 规则和参照脱节"

SAMPLE="$ROOT/android/skills/ui-patterns/references/caption-card.html"
if [ -f "$SAMPLE" ]; then
  ok "图标/文字样本存在（caption-card.html）"
  if grep -qE 'https?://|<script[^>]+src=' "$SAMPLE"; then
    bad "样本引用了外部资源 —— 离线打不开，等于没有样本"
  else
    ok "样本自包含（无外链、无外部脚本）"
  fi
else
  bad "缺可运行样本 caption-card.html"
fi

grep -q '^## 色彩预算' "$ROOT/templates/DESIGN.md.template" 2>/dev/null \
  && ok "DESIGN.md 模板有「色彩预算」节" \
  || bad "模板没有色彩预算 —— 硬编码色无处登记"

# ---- v3.9.9：§9「够用就好」 ----
grep -q '^## 9\. 够用就好' "$UI8" 2>/dev/null \
  && ok "ui-patterns §9 有「够用就好」减法清单" \
  || bad "§9 缺「够用就好」—— 只教怎么加，没教怎么停"
grep -q '删掉它，用户完成这件事的路径变了吗' "$UI8" 2>/dev/null \
  && ok "§9 给了可执行判据（删掉它，路径变了吗）" \
  || bad "§9 的判据不是可执行的"
grep -q '三条底线省了立刻出事' "$UI8" 2>/dev/null \
  && ok "§9 同时写了「不能省的」下限清单" \
  || bad "§9 只教减法不教下限 —— 会减出残废界面"
grep -q 'ui-gate.sh' "$UI8" 2>/dev/null \
  && ok "§9 说清了与门禁的分工" \
  || bad "§9 没交代和 ui-gate.sh 的关系"
# 下限清单移到了 references，正文必须指过去
grep -q 'references/enough.md' "$UI8" 2>/dev/null \
  && ok "§9 指向 references/enough.md（完整清单）" \
  || bad "§9 没指向 references —— 完整清单无处可查"

SAMPLE9="$ROOT/android/skills/ui-patterns/references/enough.html"
if [ -f "$SAMPLE9" ]; then
  ok "够用/堆料对照样本存在（enough.html）"
  if grep -qE 'https?://|<script[^>]+src=|<link[^>]+href="http' "$SAMPLE9"; then
    bad "enough.html 引用了外部资源 —— 离线打不开，等于没有样本"
  else
    ok "enough.html 自包含（无外链、无外部脚本）"
  fi
  grep -q 'solo=heap' "$SAMPLE9" 2>/dev/null \
    && ok "enough.html 有单屏模式（?solo=heap / ?solo=lean）—— 可按 411×915 度量" \
    || bad "enough.html 缺单屏模式 —— 教学页的纵向节奏不适用门禁，量不了"
  grep -q 'data-deco' "$SAMPLE9" 2>/dev/null \
    && ok "enough.html 标注了装饰元素（data-deco）—— 「删掉 30%」开关才有意义" \
    || bad "enough.html 没标装饰元素"
else
  bad "缺可运行样本 enough.html"
fi

# ---- v3.9.9：lint-ui.sh 的 EMOJI / DECOR 两条规则 ----
LINT="$ROOT/android/scripts/lint-ui.sh"
grep -q '"EMOJI"' "$LINT" 2>/dev/null \
  && ok "lint-ui.sh 有 EMOJI 规则（emoji 当图标）" \
  || bad "lint-ui.sh 缺 EMOJI 规则 —— emoji 当图标没人拦"
grep -q '"DECOR"' "$LINT" 2>/dev/null \
  && ok "lint-ui.sh 有 DECOR 规则（装饰密度）" \
  || bad "lint-ui.sh 缺 DECOR 规则 —— 「做得多」全靠自觉"

# 行为回归：emoji 要报、装饰密度要报、注释里的 emoji 不该报、单个装饰不该报
if [ -n "${TMP:-}" ]; then
  DEC="$TMP/decor"
  rm -rf "$DEC"; mkdir -p "$DEC/app/src/main/java/demo"
  cat > "$DEC/app/src/main/java/demo/Heavy.kt" <<'KT'
package demo
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.draw.blur
@Composable
fun Heavy() {
    val g = Brush.linearGradient(listOf())
    Box(modifier = Modifier.shadow(3.dp))
    Box(modifier = Modifier.blur(8.dp))
    Text("🎉 恭喜")
}
KT
  cat > "$DEC/app/src/main/java/demo/Light.kt" <<'KT'
package demo
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.shadow
@Composable
fun Light() {
    // 注释里的 🎉 不该报
    Box(modifier = Modifier.shadow(3.dp))
}
KT
  OUT="$(bash "$LINT" "$DEC" --style md3 2>&1 || true)"
  printf '%s' "$OUT" | grep -q 'EMOJI' \
    && ok "v3.9.9：emoji 被 EMOJI 规则报出" \
    || bad "v3.9.9：emoji 没被报出"
  printf '%s' "$OUT" | grep -q 'DECOR' \
    && ok "v3.9.9：装饰密度超阈被 DECOR 规则报出" \
    || bad "v3.9.9：装饰密度没被报出"
  # Light.kt 里只有注释 emoji + 1 处装饰，不该报
  printf '%s' "$OUT" | grep 'Light.kt' | grep -qE 'EMOJI|DECOR' \
    && bad "v3.9.9：注释里的 emoji / 单个装饰被误报" \
    || ok "v3.9.9：注释里的 emoji 与单个装饰不误报"
fi

# ---- v3.9.10：动作反馈（NOFEEDBACK / NOSTATE）+ §6.5 ----
grep -q '"NOFEEDBACK"' "$LINT" 2>/dev/null \
  && ok "lint-ui.sh 有 NOFEEDBACK 规则（点了没回音）" \
  || bad "lint-ui.sh 缺 NOFEEDBACK 规则 —— 静默失败没人拦"
grep -q '"NOSTATE"' "$LINT" 2>/dev/null \
  && ok "lint-ui.sh 有 NOSTATE 规则（点了没反应）" \
  || bad "lint-ui.sh 缺 NOSTATE 规则 —— 用户连点没人拦"
grep -q '^## 6\.5 ' "$ROOT/android/skills/ui-patterns/SKILL.md" 2>/dev/null \
  && ok "ui-patterns 有 §6.5 动作反馈章节" \
  || bad "ui-patterns 缺 §6.5 —— 动作反馈没有规范"
[ -f "$ROOT/android/skills/ui-patterns/references/action-feedback.md" ] \
  && ok "有 references/action-feedback.md（实现细节）" \
  || bad "缺 references/action-feedback.md"
[ -f "$ROOT/android/skills/ui-patterns/references/action-feedback.html" ] \
  && ok "有 references/action-feedback.html（静默版 vs 三段式对照）" \
  || bad "缺 references/action-feedback.html"
grep -q 'action-feedback.md' "$ROOT/android/skills/ui-patterns/SKILL.md" 2>/dev/null \
  && ok "§6.5 指向 references/action-feedback.md" \
  || bad "§6.5 没指向 references —— 实现细节无处可查"

# 行为回归：有点击无提示 → 报；有点击有提示有状态 → 不报；无点击 → 不报
if [ -n "${TMP:-}" ]; then
  FB="$TMP/feedback"
  rm -rf "$FB"; mkdir -p "$FB/silent/app/src/main/java/demo" "$FB/good/app/src/main/java/demo" "$FB/none/app/src/main/java/demo"
  cat > "$FB/silent/app/src/main/java/demo/Silent.kt" <<'KT'
package demo
import androidx.compose.material3.Button
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
@Composable
fun Silent(onRefresh: () -> Unit) {
    Button(onClick = onRefresh) { Text("刷新余额") }
}
KT
  cat > "$FB/good/app/src/main/java/demo/Good.kt" <<'KT'
package demo
import androidx.compose.material3.Button
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
@Composable
fun Good(isRefreshing: Boolean, snack: SnackbarHostState, onRefresh: () -> Unit) {
    Button(onClick = onRefresh, enabled = !isRefreshing) { Text("刷新余额") }
}
KT
  cat > "$FB/none/app/src/main/java/demo/None.kt" <<'KT'
package demo
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
@Composable
fun None() { Text("静态页") }
KT
  OUT_S="$(bash "$LINT" "$FB/silent" --style md3 2>&1 || true)"
  OUT_G="$(bash "$LINT" "$FB/good" --style md3 2>&1 || true)"
  OUT_N="$(bash "$LINT" "$FB/none" --style md3 2>&1 || true)"
  printf '%s' "$OUT_S" | grep -q 'NOFEEDBACK' \
    && ok "v3.9.10：点了没提示被 NOFEEDBACK 报出" \
    || bad "v3.9.10：点了没提示没被报出"
  printf '%s' "$OUT_S" | grep -q 'NOSTATE' \
    && ok "v3.9.10：点了没状态被 NOSTATE 报出" \
    || bad "v3.9.10：点了没状态没被报出"
  printf '%s' "$OUT_G" | grep -qE 'NOFEEDBACK|NOSTATE' \
    && bad "v3.9.10：有提示有状态的正确写法被误报" \
    || ok "v3.9.10：有提示有状态不误报"
  printf '%s' "$OUT_N" | grep -qE 'NOFEEDBACK|NOSTATE' \
    && bad "v3.9.10：没有可点击元素的页面被误报" \
    || ok "v3.9.10：无点击元素不误报"
fi

# ---- v3.9.11：无源元素（NOORIGIN / FAKEDATA）+ §10 ----
head_ "v3.9.11：无源元素"
UI="$ROOT/android/skills/ui-patterns/SKILL.md"
LINT="$ROOT/android/scripts/lint-ui.sh"

grep -q '^## 10\. 无源元素' "$UI" 2>/dev/null \
  && ok "ui-patterns 有 §10 无源元素" \
  || bad "ui-patterns 缺 §10 —— 「凭空多出来的日期」没人管"
grep -q '三问漏斗' "$UI" 2>/dev/null \
  && ok "§10 有三问漏斗判据" \
  || bad "§10 缺三问漏斗"
grep -q 'references/no-origin.md' "$UI" 2>/dev/null \
  && ok "§10 指向 references/no-origin.md" \
  || bad "§10 没指向 no-origin.md"

NORIGIN="$ROOT/android/skills/ui-patterns/references/no-origin.md"
[ -f "$NORIGIN" ] \
  && ok "references/no-origin.md 存在（12 类清单 + 社区出处）" \
  || bad "缺 references/no-origin.md"
grep -q 'fake chrome' "$NORIGIN" 2>/dev/null \
  && ok "no-origin.md 登记了社区叫法（fake chrome）" \
  || bad "no-origin.md 没登记社区出处"
grep -q 'best practice trap' "$NORIGIN" 2>/dev/null \
  && ok "no-origin.md 登记了 best practice trap" \
  || bad "no-origin.md 没登记 best practice trap"
grep -q '41.1%' "$NORIGIN" 2>/dev/null \
  && ok "no-origin.md 引了 CMU 的 41.1% 推断准确率" \
  || bad "no-origin.md 没引数据"

SAMPLE10="$ROOT/android/skills/ui-patterns/references/no-origin.html"
[ -f "$SAMPLE10" ] \
  && ok "无源元素对照样本存在（no-origin.html）" \
  || bad "缺可运行样本 no-origin.html"
if [ -f "$SAMPLE10" ]; then
  grep -qE 'src="http|href="http|@import' "$SAMPLE10" 2>/dev/null \
    && bad "no-origin.html 引用了外部资源 —— 离线打不开，等于没有样本" \
    || ok "no-origin.html 自包含（无外链、无外部脚本）"
  grep -q 'solo=heap' "$SAMPLE10" 2>/dev/null \
    && ok "no-origin.html 有单屏模式（?solo=heap / ?solo=lean）—— 可按 411×915 度量" \
    || bad "no-origin.html 缺单屏模式 —— 教学页的纵向节奏不适用门禁，量不了"
  grep -q 'data-noorigin' "$SAMPLE10" 2>/dev/null \
    && ok "no-origin.html 标注了无源元素（data-noorigin）—— 一眼看出哪几行是编的" \
    || bad "no-origin.html 没标无源元素"
fi

grep -q '"NOORIGIN"' "$LINT" 2>/dev/null \
  && ok "lint-ui.sh 有 NOORIGIN 规则（界面自己取当前时间）" \
  || bad "lint-ui.sh 缺 NOORIGIN 规则 —— 凭空多出来的日期没人拦"
grep -q '"FAKEDATA"' "$LINT" 2>/dev/null \
  && ok "lint-ui.sh 有 FAKEDATA 规则（硬编码伪状态/伪统计）" \
  || bad "lint-ui.sh 缺 FAKEDATA 规则 —— 编造的统计数字没人拦"

# ---- v3.9.11 行为回归：三条正例 + 三条负例 ----
NO_TMP="$TMP/noorigin"
mkdir -p "$NO_TMP/app/src/main/java/ui"
printf 'rootProject.name = "noorigin"\n' > "$NO_TMP/settings.gradle"
cat > "$NO_TMP/app/src/main/java/ui/Bad.kt" <<'KT'
package ui
import androidx.compose.runtime.Composable
import java.time.LocalDate

@Composable
fun Bad() {
    Text("2026年12月5日")
    Text("v1.2.0")
    Text("99.9% 可用")
    val today = LocalDate.now()
    Text("$today")
}
KT
cat > "$NO_TMP/app/src/main/java/ui/Good.kt" <<'KT'
package ui
import androidx.compose.runtime.Composable

@Composable
fun Good(snapshot: Snapshot) {
    // ui-allow: NOORIGIN 这个日期来自后端快照接口 Snapshot.date
    Text(snapshot.dateLabel)
    Text("共 3 项")
}
KT
OUT_NO="$(bash "$LINT" "$NO_TMP/app/src/main/java" --style md3 2>&1 || true)"
printf '%s' "$OUT_NO" | grep -q 'NOORIGIN' \
  && ok "v3.9.11：界面自己取当前时间被 NOORIGIN 报出" \
  || bad "v3.9.11：界面自己取当前时间没被报出"
printf '%s' "$OUT_NO" | grep -q 'FAKEDATA' \
  && ok "v3.9.11：硬编码伪统计被 FAKEDATA 报出" \
  || bad "v3.9.11：硬编码伪统计没被报出"
printf '%s' "$OUT_NO" | grep 'Good.kt' | grep -qE 'NOORIGIN|FAKEDATA' \
  && bad "v3.9.11：已豁免 / 无源的正确写法被误报" \
  || ok "v3.9.11：已豁免的写法不误报"

# 数据层取时间不该报
cat > "$NO_TMP/app/src/main/java/ui/Repo.kt" <<'KT'
package ui
import java.time.LocalDate

class SnapshotRepo {
    fun fetch(): LocalDate = LocalDate.now()
}
KT
OUT_NO2="$(bash "$LINT" "$NO_TMP/app/src/main/java" --style md3 2>&1 || true)"
printf '%s' "$OUT_NO2" | grep 'Repo.kt' | grep -q 'NOORIGIN' \
  && bad "v3.9.11：数据层取时间被误报（那是它该干的事）" \
  || ok "v3.9.11：数据层取时间不误报"

# ---- 判据行为：登记放行 / 未登记报出 / strict 升级 ----
BUD="$TMP/budget"
mkdir -p "$BUD/app/src/main/java/ui"
printf 'rootProject.name = "budget"\n' > "$BUD/settings.gradle"
cat > "$BUD/DESIGN.md" <<'MD'
# DESIGN.md

## 色彩预算

| 色值 | 用在哪 | 为什么非得是彩色 |
|---|---|---|
| #5E6AD2 | 主按钮 | 品牌唯一强调色 |
MD
cat > "$BUD/app/src/main/java/ui/Home.kt" <<'KT'
package ui
@Composable
fun Home() {
    val ok = Color(0xFF5E6AD2)
    val bad = Color(0xFFFF0000)
}
KT

( cd "$BUD" && bash "$ROOT/android/scripts/lint-ui.sh" app/src/main/java --style md3 > "$TMP/budget-warn.log" 2>&1 )
BW=$?
if [ "$BW" = "0" ] && grep -q 'COLOR-BUDGET' "$TMP/budget-warn.log"; then
  ok "未登记的彩色被报出（默认 WARN，不阻塞）"
else
  bad "未登记的彩色没被报出（退出码 $BW）"
fi
grep -q 'FFFF0000' "$TMP/budget-warn.log" \
  && ok "报出的是未登记那一个，不是全部" \
  || bad "报出的位置不对"
if grep -A3 'COLOR-BUDGET' "$TMP/budget-warn.log" | grep -q '5E6AD2'; then
  bad "已登记的色值仍被报出 —— 白名单没生效"
else
  ok "已登记的色值放行"
fi

( cd "$BUD" && bash "$ROOT/android/scripts/lint-ui.sh" app/src/main/java --style md3 --strict-color > "$TMP/budget-strict.log" 2>&1 )
BS=$?
if [ "$BS" = "1" ] && grep -q 'ERROR \[COLOR-BUDGET\]' "$TMP/budget-strict.log"; then
  ok "--strict-color 把未举证的彩色升级为 ERROR"
else
  bad "--strict-color 没有生效（退出码 $BS）"
fi

# 全部登记后必须干净
cat > "$BUD/app/src/main/java/ui/Home.kt" <<'KT'
package ui
@Composable
fun Home() {
    val ok = Color(0xFF5E6AD2)
    val warn = Color(0xFFFF0000)
}
KT
cat >> "$BUD/DESIGN.md" <<'MD'
| #FF0000 | 错误提示 | 失败状态必须用语义红 |
MD
( cd "$BUD" && bash "$ROOT/android/scripts/lint-ui.sh" app/src/main/java --style md3 --strict-color > "$TMP/budget-ok.log" 2>&1 )
BO=$?
if [ "$BO" = "0" ] && ! grep -q 'COLOR-BUDGET' "$TMP/budget-ok.log"; then
  ok "全部登记后放行（预算表可闭环）"
else
  bad "登记完整仍被拦（退出码 $BO）"
fi


# ---------------------------------------------------------------- 24.9 v3.9.8
# 判据方向修正：门禁曾把「克制」判成「散」。
# 这组用例防止以后有人把判据改回「档数越少越好」。

# ① 新判据必须接进门禁，且旧判据不能再作为阻塞项
if grep -qF '"key": "gap_body_singletons"' "$GATE"; then
  ok "ui-gate 接入了孤立间隙档数（v3.9.8）"
else
  bad "ui-gate 没接入 gap_body_singletons —— 判据方向修正丢失"
fi
if grep -qF '"key": "gap_effective_tiers"' "$GATE"; then
  bad "ui-gate 仍在用 gap_effective_tiers 判阻塞 —— 它奖励均质、惩罚分层"
else
  ok "ui-gate 不再把「间隙档数」当阻塞项"
fi
if grep -qF '"key": "gap_outlier_ratio_body"' "$GATE"; then
  ok "ui-gate 改用中段离群比（排除末尾 CTA 留白）"
else
  bad "ui-gate 没用 gap_outlier_ratio_body —— CTA 前留白仍会被判成大洞"
fi
if grep -qF '"key": "gap_outlier_ratio"' "$GATE"; then
  bad "ui-gate 仍在用含 CTA 留白的 gap_outlier_ratio"
else
  ok "ui-gate 不再用含 CTA 留白的离群比"
fi

# ② 度量层必须真的产出这些量
for k in gap_body_singletons gap_body_tiers gap_body_reuse \
         gap_outlier_ratio_body tail_cta_detected tail_void_dp; do
  if grep -qF "\"$k\"" "$MEASURE"; then
    ok "measure.py 产出 $k"
  else
    bad "measure.py 没产出 $k —— 门禁会判 undef"
  fi
done

# ③ 缩略图切段阈值不能写死
if grep -n 'segment_rows(s_rows, gap=6)' "$MEASURE" >/dev/null 2>&1; then
  bad "measure.py 缩略图切段仍写死 gap=6 —— 分辨率耦合"
else
  ok "measure.py 缩略图切段阈值按 dp 换算"
fi
if grep -q 'small_px_per_dp' "$MEASURE" && grep -q 'small_gap' "$MEASURE"; then
  ok "measure.py 缩略图阈值与 full_segs 同口径"
else
  bad "measure.py 缺缩略图 dp 换算变量"
fi

# ④ 通栏 Hero 必须参与焦点（只有矮通栏才跳过）
if grep -q 'seg_h_dp <= 96.0' "$MEASURE"; then
  ok "measure.py 只跳过矮通栏（≤96dp），通栏 Hero 参与焦点"
else
  bad "measure.py 通栏跳过规则没有高度上限 —— 大块 Hero 会被删出候选"
fi

# ⑤ 行为回归：认真设计页必须过、典型 AI 页不再被误判、真病灶必须拦住
if [ -n "${TMP:-}" ] && [ -d "$TMP" ]; then
  # 构造一个「末尾固定 CTA + 分层」的好屏
  python3 - "$TMP" <<'PYEOF'
import sys, numpy as np
from PIL import Image
t = sys.argv[1]
arr = np.full((915, 411, 3), 250.0)
y = 60
for gap in (32, 8, 8, 8, 16, 16, 16, 32, 32, 8, 8, 8):
    arr[y:y+28, 20:391] = (40, 40, 40); y += 28 + gap
arr[915-28-48:915-28, 20:391] = (40, 40, 40)   # 贴底宽矮操作区
Image.fromarray(arr.astype(np.uint8)).save(f"{t}/v398_good.png")

# 真病灶：中间一个大洞
arr = np.full((915, 411, 3), 250.0)
y = 60
for gap in (12, 12, 12, 190, 12, 12):
    arr[y:y+44, 20:391] = (40, 40, 40); y += 44 + gap
Image.fromarray(arr.astype(np.uint8)).save(f"{t}/v398_hole.png")

# 随手写的散：间距互不相同
arr = np.full((915, 411, 3), 250.0)
y = 60
for gap in (9, 31, 13, 47, 5, 22, 38, 11, 26):
    arr[y:y+40, 20:391] = (40, 40, 40); y += 40 + gap
Image.fromarray(arr.astype(np.uint8)).save(f"{t}/v398_scatter.png")
PYEOF

  if bash "$GATE" "$TMP/v398_good.png" --dp-width 411 --dp-height 915 >/dev/null 2>&1; then
    ok "v3.9.8：分层 + 末尾 CTA 的屏通过（旧版会判 FAIL）"
  else
    bad "v3.9.8：分层 + 末尾 CTA 的屏仍被误判"
  fi
  if bash "$GATE" "$TMP/v398_hole.png" --dp-width 411 --dp-height 915 >/dev/null 2>&1; then
    bad "v3.9.8：中间大洞没被拦住 —— 中段离群比失效"
  else
    ok "v3.9.8：中间大洞仍被拦住"
  fi
  if bash "$GATE" "$TMP/v398_scatter.png" --dp-width 411 --dp-height 915 >/dev/null 2>&1; then
    bad "v3.9.8：随手写的散没被拦住 —— 孤立档判据失效"
  else
    ok "v3.9.8：随手写的散被孤立档拦住（旧版会漏）"
  fi
fi

# ⑥ 度量自测必须包含 v3.9.8 用例
if grep -q 'case_layered_vs_scattered' "$ROOT/android/scripts/test_measure.py"; then
  ok "test_measure.py 含 v3.9.8 分层/散回归用例"
else
  bad "test_measure.py 缺 v3.9.8 回归用例"
fi

# ---------------------------------------------------------------- v3.9.12

head_ "v3.9.12：焦点软判 + 缩略图 + 靶子 + 五个决定"

UI12="$ROOT/android/skills/android-design-direction"
G12="$ROOT/android/scripts/ui-gate.sh"

# 1) 焦点不再当阻塞项
if grep -q '"key": "focus_ratio"' "$G12" 2>/dev/null; then
  bad "ui-gate 仍把焦点比放进 THRESHOLDS —— 焦点误判会回来"
else
  ok "ui-gate 不再把焦点比当阻塞项（v3.9.12）"
fi
grep -q 'FOCUS_PROFILES' "$G12" 2>/dev/null \
  && ok "ui-gate 有屏型分档（list/detail/form/dashboard/empty）" \
  || bad "ui-gate 缺屏型分档 —— 列表页会被详情页的尺子误杀"
grep -q '\-\-profile' "$G12" 2>/dev/null \
  && ok "ui-gate 提供 --profile" \
  || bad "ui-gate 缺 --profile 参数"
grep -q 'NO_TEXT' "$G12" 2>/dev/null \
  && ok "ui-gate 有「多块零文字 = 线框」判据" \
  || bad "ui-gate 缺无文字判据 —— 焦点软判后线框会漏过"

# 2) 行为：「4 块等重但有文字」只提示、不阻塞；「4 块无文字」仍拦
python3 - "$TMP" <<'PYEOF12'
import sys, numpy as np
from PIL import Image
t = sys.argv[1]
W, H = 411, 915
a = np.full((H, W, 3), 250.0)
for i, y in enumerate((80, 260, 440, 620)):
    a[y:y+120, 20:391] = (232, 236, 244)
    a[y+30:y+48, 40:300] = (50, 50, 55)        # 有文字
Image.fromarray(a.astype(np.uint8)).save(f"{t}/equal4_text.png")
b = np.full((H, W, 3), 250.0)
for y in (80, 260, 440, 620):
    b[y:y+120, 20:391] = (232, 236, 244)       # 无文字
Image.fromarray(b.astype(np.uint8)).save(f"{t}/equal4_notext.png")
PYEOF12

OUT12="$(bash "$G12" "$TMP/equal4_text.png" --profile detail 2>&1 || true)"
printf '%s' "$OUT12" | grep -q '焦点偏弱' \
  && ok "v3.9.12：等重块在 detail 下被提示「焦点偏弱」" \
  || bad "v3.9.12：detail 屏等重块没有焦点提示"
if bash "$G12" "$TMP/equal4_text.png" --profile detail >/dev/null 2>&1; then
  ok "v3.9.12：焦点提示不阻塞（等重但有文字仍可交付）"
else
  bad "v3.9.12：焦点提示仍在阻塞 —— 又变回硬判了"
fi
if bash "$G12" "$TMP/equal4_notext.png" --profile detail >/dev/null 2>&1; then
  bad "v3.9.12：零文字的线框屏被放行 —— 无文字判据失效"
else
  ok "v3.9.12：零文字的线框屏仍被拦住"
fi

# 3) 缩略图工具
if [ -x "$ROOT/android/scripts/thumb.py" ] || [ -f "$ROOT/android/scripts/thumb.py" ]; then
  ok "thumb.py 存在"
else
  bad "缺 android/scripts/thumb.py —— 层级只剩数字可看"
fi
TH12="$TMP/th12"
mkdir -p "$TH12/src"
python3 - "$TH12/src" <<'PYEOF12'
import sys, numpy as np
from PIL import Image
W, H = 411, 915
a = np.full((H, W, 3), 250.0)
a[100:300, 20:391] = (30, 30, 30)
a[400:700, 20:391] = (232, 236, 244)
Image.fromarray(a.astype(np.uint8)).save(f"{sys.argv[1]}/s.png")
PYEOF12
if python3 "$ROOT/android/scripts/thumb.py" "$TH12/src" --out "$TH12/out" --grid >/dev/null 2>&1 \
   && [ -f "$TH12/out/s.thumb.png" ] && [ -f "$TH12/out/s.gray.png" ] && [ -f "$TH12/out/s.grid.png" ]; then
  ok "thumb.py 产出缩略 / 灰度 / 九宫格三件套"
else
  bad "thumb.py 没产出三件套"
fi
grep -q 'thumb.py' "$ROOT/android/scripts/ui-render.sh" 2>/dev/null \
  && ok "ui-render.sh 自动生成缩略图" \
  || bad "ui-render.sh 没接缩略图 —— 模型仍然只看原图"
grep -q '缩略图三问' "$ROOT/android/skills/android-ui-visual/SKILL.md" 2>/dev/null \
  && ok "android-ui-visual 写入缩略图三问" \
  || bad "android-ui-visual 缺缩略图三问"

# 4) 靶子检查
TC12="$ROOT/android/scripts/target-check.sh"
if [ -f "$TC12" ]; then
  ok "target-check.sh 存在"
else
  bad "缺 target-check.sh —— 开工前没人确认靶子"
fi
mkdir -p "$TMP/tc-empty"
if bash "$TC12" "$TMP/tc-empty" >/dev/null 2>&1; then
  bad "target-check 对空项目应判不通过"
else
  ok "target-check 拦住没有靶子的项目"
fi
mkdir -p "$TMP/tc-ok/reference" "$TMP/tc-ok/app/src/main/java"
printf '# DESIGN\n\n## 1. 参照物\n\n- Linear —— 借鉴点：命令面板全文字\n- Things —— 借鉴点：主任务超大字号\n\n## 2. 色板\n\n| 背景 | #0B0B0C | 底 |\n' > "$TMP/tc-ok/DESIGN.md"
python3 - "$TMP/tc-ok/reference" <<'PYEOF12'
import sys
from PIL import Image
for i in (1, 2):
    Image.new("RGB", (80, 160), (20, 20, 20)).save(f"{sys.argv[1]}/ref-0{i}.png")
PYEOF12
bash "$TC12" "$TMP/tc-ok" >/dev/null 2>&1 \
  && ok "target-check 放行齐备的项目" \
  || bad "target-check 误拦了齐备的项目"

# 5) 五个决定
DEC="$UI12/references/decisions.md"
if [ -f "$DEC" ]; then
  ok "decisions.md 存在"
  for d in D1 D2 D3 D4 D5; do
    grep -q "## $d" "$DEC" && continue
    bad "decisions.md 缺 $d"
  done
else
  bad "缺 android-design-direction/references/decisions.md"
fi
grep -q 'decisions.md' "$UI12/SKILL.md" 2>/dev/null \
  && ok "方向技能指向五个决定" \
  || bad "方向技能没指向 decisions.md"
grep -q 'decisions.md' "$ROOT/android/commands/ui-screen.md" 2>/dev/null \
  && ok "ui-screen 接入五个决定" \
  || bad "ui-screen 没接入五个决定"

grep -q 'thumb.py' "$ROOT/install.sh" 2>/dev/null \
  && ok "install.sh 会把 thumb.py 装进项目" \
  || bad "install.sh 漏装 thumb.py —— ui-render 的缩略图会静默失败"
grep -q 'target-check.sh' "$ROOT/install.sh" 2>/dev/null \
  && ok "install.sh 会把 target-check.sh 装进项目" \
  || bad "install.sh 漏装 target-check.sh"

# 6) 文档与实现不许再打架
grep -q '纵向间隙档数' "$ROOT/android/skills/android-ui-visual/SKILL.md" 2>/dev/null \
  && bad "android-ui-visual 还在讲已被删除的「纵向间隙档数」" \
  || ok "android-ui-visual 的指标表已跟上实现"
grep -q '焦点比 ≥ 3' "$ROOT/android/CLAUDE.md" 2>/dev/null \
  && bad "CLAUDE.md 还写着「焦点比 ≥ 3」硬规则" \
  || ok "CLAUDE.md 的焦点规则已改成三问"
grep -q 'ui-gate.sh' "$ROOT/android/skills/android-ui-visual/SKILL.md" 2>/dev/null \
  && grep -q '\-\-profile' "$ROOT/android/skills/android-ui-visual/SKILL.md" 2>/dev/null \
  && ok "视觉技能交代了 --profile" \
  || bad "视觉技能没交代 --profile"

# ---------------------------------------------------------------- v3.9.13

head_ "v3.9.13：tidy 构图 + decisions 诚实标注 + 样板反馈示范"

# 1) tidy-layout.md
TIDY="$ROOT/android/skills/ui-patterns/references/tidy-layout.md"
if [ -f "$TIDY" ]; then
  ok "tidy-layout.md 存在"
  for kw in "FAB" "8dp" "24dp" "圆角统一" "布局不变性" "spelled out" "m3e-canvas"; do
    grep -q "$kw" "$TIDY" 2>/dev/null \
      && continue \
      || bad "tidy-layout.md 缺关键词：$kw"
  done
  ok "tidy-layout.md 关键判据齐全（四位置 / 两档行距 / 同族合并 / 圆角 / 不变性 / brief 写法）"
else
  bad "缺 tidy-layout.md —— 布局位置问题没人管"
fi
grep -q "tidy" "$ROOT/android/skills/m3e-ui/SKILL.md" 2>/dev/null \
  && ok "m3e-ui §1 引用 tidy 规则" \
  || bad "m3e-ui 没引用 tidy 构图"

# 2) COMMUNITY.md 登记
COM="$ROOT/templates/reference/COMMUNITY.md"
grep -q "m3e-canvas" "$COM" 2>/dev/null \
  && ok "COMMUNITY.md 登记了 m3e-canvas" \
  || bad "COMMUNITY.md 没登记 m3e-canvas"
grep -q "没采纳什么" "$COM" 2>/dev/null \
  && ok "COMMUNITY.md 写明了没采纳什么" \
  || bad "COMMUNITY.md 只写采纳不写拒绝 —— 收录门槛失效"

# 3) decisions.md 诚实标注
DEC="$ROOT/android/skills/android-design-direction/references/decisions.md"
grep -q "本包的创作主张" "$DEC" 2>/dev/null \
  && ok "decisions.md 标注了「本包主张，非官方规范」" \
  || bad "decisions.md 没标注主张性质 —— 拍脑袋数值会被当成官方标准"

# 4) 样板反馈示范（§6.5）
GS13="$ROOT/android/skills/m3e-ui/references/golden-screen.kt"
grep -q "SnackbarHost" "$GS13" 2>/dev/null \
  && ok "m3e golden-screen 自带 Snackbar 反馈骨架" \
  || bad "m3e golden-screen 缺反馈示范 —— 复制起点没有回音"
grep -q "onClick = {}" "$GS13" 2>/dev/null \
  && bad "m3e golden-screen 仍有空 onClick —— 违反 §6.5" \
  || ok "m3e golden-screen 无空 onClick"

# ---------------------------------------------------------------- 汇总

printf '\n════════════════════════════════════════════════════════════\n'
printf 'PASS: %d    FAIL: %d\n' "$PASS" "$FAIL"
if [ "$FAIL" -gt 0 ]; then
  printf '结论：武器包自检未通过。\n'
  exit 1
fi
printf '结论：武器包自检通过。\n'
