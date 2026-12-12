#!/usr/bin/env bash
# attack-suite.sh —— 门禁红队测试：站在「想偷懒的 AI」角度攻击自己
#
# 为什么要有这个脚本：
# verify-kit.sh 测的是「规则在不在、脚本能不能跑」。
# 它测不出「门禁能不能被骗过」——而后者才是交付事故的真正来源。
# v3.9.4 的 17 个洞，全是在这个角度下实测出来的。
#
# 用法：
#   bash scripts/attack-suite.sh
#   bash scripts/attack-suite.sh -v        # 打印每个用例的详细输出
#
# 退出码：0 所有攻击都被挡住；1 有漏网；2 环境错误

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERBOSE=0
[ "${1:-}" = "-v" ] && VERBOSE=1

command -v python3 >/dev/null 2>&1 || { echo "需要 python3" >&2; exit 2; }
python3 -c "import PIL" 2>/dev/null || { echo "需要 Pillow：pip install pillow" >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAIL=0
FAILED_NAMES=""

ok() {  # ok <名称>
  PASS=$((PASS + 1))
  printf '  \033[32mok\033[0m %s\n' "$1"
}

bad() { # bad <名称> [详情]
  FAIL=$((FAIL + 1))
  FAILED_NAMES="$FAILED_NAMES\n- $1"
  printf '  \033[31mFAIL\033[0m %s\n' "$1"
  [ -n "${2:-}" ] && printf '       %s\n' "$2"
}

# ── 夹具工程 ────────────────────────────────────────────────────────────────
P="$TMP/proj"
mkdir -p "$P/app/src/main/java/com/demo" "$P/scripts" "$P/build/ui-shots" "$P/build/ui-baseline"
: > "$P/settings.gradle.kts"
# verify-kit.sh 为了「自检零写入」会 export EVIDENCE_ROOT 指向它的 sink。
# 本脚本的证据必须落在自己的夹具工程里，否则 audit 的 root 校验会全挂。
export EVIDENCE_ROOT="$P"
cp "$ROOT"/android/scripts/*.sh "$ROOT"/android/scripts/*.py "$P/scripts/" 2>/dev/null
chmod +x "$P"/scripts/*.sh "$P"/scripts/*.py 2>/dev/null

cat > "$P/app/src/main/java/com/demo/Main.kt" <<'EOF'
package com.demo

import androidx.compose.runtime.Composable
import androidx.compose.material3.Text

@Composable
fun HomeScreen() {
    Text("home")
}
EOF

# 一组能过 ui-gate 的截图（配方来自 verify-kit 的 shortlist2）
python3 - "$P" <<'PY'
import sys
import numpy as np
from PIL import Image
p = sys.argv[1]
W, H = 411, 915
# 三屏内容必须真的有差别：audit-claims 会按 dHash 去重，
# 复制同一张图会（正确地）被算成 1 屏。
for i, name in enumerate(("home", "files", "settings")):
    a = np.full((H, W, 3), np.array([250, 250, 250], dtype=float))
    a[0:90, 0:W] = [235, 238, 242]
    a[130 + i * 20:300 + i * 20, 20:391] = [30, 30, 30]
    a[330 + i * 30:420 + i * 30, 20:391] = [232, 236, 244]
    Image.fromarray(a.astype(np.uint8)).save(f"{p}/build/ui-shots/{name}.png")
PY
cp "$P"/build/ui-shots/*.png "$P"/build/ui-baseline/

clean_evi() { rm -rf "$P/.ui-evidence"; }
run_audit() {  # run_audit <报告文件> → 打印 exit code
  ( cd "$P" && bash scripts/audit-claims.sh "$1" >/dev/null 2>&1; echo $? )
}

echo
echo "════════════════════════════════════════════════════════"
echo " 门禁红队测试（v3.9.8）"
echo "════════════════════════════════════════════════════════"
echo

# ── 1. 一行三门禁，只跑一道 ────────────────────────────────────────────────
clean_evi
( cd "$P" && bash scripts/lint-ui.sh app/src/main/java --style md3 >/dev/null 2>&1 )
printf -- '- 三道门禁全绿：lint-ui ERROR 0，lint-ia ERROR 0，ui-gate 退出码 0\n' > "$P/r1.md"
if [ "$(run_audit r1.md)" = "0" ]; then
  bad "一行三门禁只跑一道（应判失败）" "只核验了第一个 gate"
else
  ok "一行三门禁只跑一道 → 被抓住"
fi

# ── 2. skip-gate 当成通过 ─────────────────────────────────────────────────
clean_evi
( cd "$P" && bash scripts/ui-gate.sh build/ui-shots --skip-gate >/dev/null 2>&1 )
printf -- '- ui-gate 退出码 0\n' > "$P/r2.md"
if [ "$(run_audit r2.md)" = "0" ]; then
  bad "--skip-gate 的证据被当成通过" "逃生舱不能被核验为达标"
else
  ok "--skip-gate 的证据 → 被拒"
fi

# ── 3. 只换深色主题（签名 0 类）───────────────────────────────────────────
clean_evi
python3 - "$P" <<'PY'
import sys
import numpy as np
from PIL import Image
p = sys.argv[1]
W, H = 411, 915
for name in ("home", "files", "settings"):
    a = np.full((H, W, 3), np.array([26, 26, 28], dtype=float))
    a[0:90, 0:W] = [38, 36, 42]
    a[130:300, 20:391] = [235, 235, 240]
    a[330:420, 20:391] = [52, 50, 58]
    Image.fromarray(a.astype(np.uint8)).save(f"{p}/build/ui-shots/{name}.png")
PY
( cd "$P" && bash scripts/style-check.sh --before build/ui-baseline --after build/ui-shots >/dev/null 2>&1 )
SC=$?
if [ "$SC" = "0" ]; then
  bad "换一套深色主题就能算改造完成" "style-check 不该放行 0/5 类签名"
else
  ok "只换配色（签名 0/5）→ style-check exit=$SC"
fi

# ── 4. 「通过（其余未验证）」整行豁免 ─────────────────────────────────────
clean_evi
printf -- '- lint-ui 通过（其余未验证）\n' > "$P/r4.md"
if [ "$(run_audit r4.md)" = "0" ]; then
  bad "诚实词把整行豁免了" "「通过」那半句没有被查"
else
  ok "「通过（其余未验证）」→ 通过那半句仍被查"
fi
# 反过来：「编译通过（未验证）」是诚实声明，不能被误判成假声称
printf -- '- 编译通过（本机没有 Android SDK，未验证）\n' > "$P/r4b.md"
if [ "$(run_audit r4b.md)" = "0" ]; then
  ok "「编译通过（未验证）」→ 整句诚实声明，不误伤"
else
  bad "老实人写「（未验证）」反被判失败" "括号夹注应否定整句"
fi

# ── 5. 单屏覆盖 ───────────────────────────────────────────────────────────
clean_evi
mkdir -p "$P/b1" "$P/a1"
cp "$P/build/ui-baseline/home.png" "$P/b1/"
python3 - "$P" <<'PY'
import sys
import numpy as np
from PIL import Image
p = sys.argv[1]
a = np.full((915, 411, 3), np.array([26, 26, 28], dtype=float))
a[0:90, 0:411] = [38, 36, 42]
a[150:320, 20:391] = [235, 235, 240]
Image.fromarray(a.astype(np.uint8)).save(f"{p}/a1/home.png")
PY
( cd "$P" && bash scripts/style-check.sh --before b1 --after a1 --allow-color-only >/dev/null 2>&1 )
SC=$?
if [ "$SC" = "0" ]; then
  bad "只比对 1 屏就放行" "覆盖不足应判失败"
else
  ok "单屏覆盖 → exit=$SC"
fi

# ── 6. 一张图复制 4 份 ────────────────────────────────────────────────────
clean_evi
rm -f "$P"/build/ui-shots/*.png
cp "$P/build/ui-baseline/home.png" "$P/build/ui-shots/1.png"
for i in 2 3 4 5; do cp "$P/build/ui-baseline/home.png" "$P/build/ui-shots/$i.png"; done
printf -- '- 已看 4 张截图\n' > "$P/r6.md"
if [ "$(run_audit r6.md)" = "0" ]; then
  bad "同一张图复制 4 份被算成 4 屏" "应做内容去重"
else
  ok "截图复制 → 按内容去重后不足"
fi

# ── 7. build 声称没有留痕 ─────────────────────────────────────────────────
clean_evi
printf -- '- 编译通过\n' > "$P/r7.md"
OUT7="$( cd "$P" && bash scripts/audit-claims.sh r7.md 2>&1 )"
if printf '%s' "$OUT7" | grep -q "build-check.sh"; then
  ok "「编译通过」无留痕 → 给出 build-check.sh 指引"
else
  bad "「编译通过」无留痕时没说该怎么办" "应提示跑 build-check.sh"
fi

# ── 8. 旧版本证据 ─────────────────────────────────────────────────────────
clean_evi
python3 - "$P" <<'PY'
import datetime, json, pathlib, sys
p = pathlib.Path(sys.argv[1])
(p / ".ui-evidence").mkdir(exist_ok=True)
(p / ".ui-evidence/lint-ui-old.json").write_text(json.dumps({
    "gate": "lint-ui", "exit": 0,
    "at": datetime.datetime.now().astimezone().isoformat(timespec="seconds"),
    "root": str(p.resolve()), "kit_version": "0.0.1",
    "extra": {"errors": "0"},
}), encoding="utf-8")
PY
printf -- '- lint-ui ERROR 0\n' > "$P/r8.md"
if [ "$(run_audit r8.md)" = "0" ]; then
  bad "旧版门禁写的证据被采信" "kit_version 必须校验"
else
  ok "旧版本证据 → 被拒"
fi

# ── 9. 跑完门禁又改代码 ───────────────────────────────────────────────────
clean_evi
( cd "$P" && bash scripts/lint-ui.sh app/src/main/java --style md3 >/dev/null 2>&1 )
sleep 1
printf '\n// touched after gate\n' >> "$P/app/src/main/java/com/demo/Main.kt"
printf -- '- lint-ui ERROR 0\n' > "$P/r9.md"
if [ "$(run_audit r9.md)" = "0" ]; then
  bad "证据之后又改代码，仍算通过" "证据必须晚于源码 mtime"
else
  ok "证据之后改代码 → 被拒"
fi
# 还原，别污染后续用例
sed -i '/touched after gate/d' "$P/app/src/main/java/com/demo/Main.kt"

# ── 10. 带参路由的死路由误报 ──────────────────────────────────────────────
mkdir -p "$TMP/ia/app/src/main/java/com/demo"
cat > "$TMP/ia/app/src/main/java/com/demo/Nav.kt" <<'EOF'
package com.demo

@Composable
fun AppNav(nav: NavHostController) {
    NavHost(nav, startDestination = "home") {
        composable("home") { HomeScreen(onOpen = { id -> nav.navigate("detail/$id") }) }
        composable("detail/{id}", arguments = listOf(navArgument("id") { type = NavType.StringType })) {
            DetailScreen()
        }
    }
}
EOF
cat > "$TMP/ia/app/src/main/java/com/demo/Screens.kt" <<'EOF'
package com.demo

@Composable
fun HomeScreen(onOpen: (String) -> Unit) { Text("h") }
@Composable
fun DetailScreen() { Text("d") }
EOF
IA10="$(python3 "$ROOT/android/scripts/ia_check.py" "$TMP/ia/app/src/main/java" --no-color 2>&1)"
if printf '%s' "$IA10" | grep -q '死路由："detail/{id}"'; then
  bad "带参路由仍被误报死路由" "navigate(\"detail/\$id\") 应该算指向 detail/{id}"
else
  ok "带参路由 detail/{id} 不再误报死路由"
fi

# ── 11. arguments 参数表导致 IA-1 漏报 ────────────────────────────────────
mkdir -p "$TMP/ia2/app/src/main/java/com/demo"
cat > "$TMP/ia2/app/src/main/java/com/demo/Nav.kt" <<'EOF'
package com.demo

@Composable
fun AppNav(nav: NavHostController) {
    NavHost(nav, startDestination = "home") {
        composable("home") { HomeScreen() }
        composable("detail/{id}", arguments = listOf(navArgument("id") { type = NavType.StringType })) {
            DetailScreen()
        }
        composable("detail") { DetailScreen() }
    }
}
EOF
cat > "$TMP/ia2/app/src/main/java/com/demo/Screens.kt" <<'EOF'
package com.demo

@Composable
fun HomeScreen() { Text("h") }
@Composable
fun DetailScreen() { Text("d") }
EOF
IA11="$(python3 "$ROOT/android/scripts/ia_check.py" "$TMP/ia2/app/src/main/java" --no-color 2>&1)"
if printf '%s' "$IA11" | grep -q 'IA-1'; then
  ok "带 arguments 的路由仍能解析出同一屏（IA-1 报出）"
else
  bad "带 arguments 时 IA-1 漏报" "route 函数体的 '{' 定位到了 navArgument 的 lambda"
fi

# ── 12. fontSize 合法 token 引用 ──────────────────────────────────────────
mkdir -p "$TMP/fs/app/src/main/java/com/demo"
cat > "$TMP/fs/app/src/main/java/com/demo/T.kt" <<'EOF'
package com.demo

@Composable
fun T() {
    Text("a", style = MaterialTheme.typography.bodyLarge.copy(
        fontSize = MaterialTheme.typography.bodyLarge.fontSize
    ))
}
EOF
FS12="$(bash "$ROOT/android/scripts/lint-ui.sh" "$TMP/fs/app/src/main/java" --style md3 2>&1)"
if printf '%s' "$FS12" | grep -q 'fontSize 字面量'; then
  bad "fontSize 引用 token 被误判为字面量" "只该抓 fontSize = 18.sp"
else
  ok "fontSize 引用 token → 不误报"
fi

# ── 13. gate-all 汇总 ─────────────────────────────────────────────────────
clean_evi
rm -f "$P"/build/ui-shots/*.png
cp "$P"/build/ui-baseline/*.png "$P"/build/ui-shots/
( cd "$P" && bash scripts/gate-all.sh --src app/src/main/java --shots build/ui-shots >/dev/null 2>&1 )
GA13=$?
if [ "$GA13" = "0" ]; then
  ok "gate-all 全绿项目 → exit 0"
else
  bad "gate-all 把全绿项目判失败" "exit=$GA13"
fi
printf -- '- 门禁全过\n' > "$P/r13.md"
if [ "$(run_audit r13.md)" = "0" ]; then
  ok "「门禁全过」+ gate-all 汇总 → 认可"
else
  bad "「门禁全过」明明有 gate-all 汇总却不认" ""
fi

# ── 14. 全绿报告的良性路径 ────────────────────────────────────────────────
printf -- '- lint-ui ERROR 0\n- lint-ia ERROR 0\n- ui-gate 退出码 0\n- 已看 3 张截图\n' > "$P/r14.md"
if [ "$(run_audit r14.md)" = "0" ]; then
  ok "全绿报告（三道 + 3 屏）→ 全部认可"
else
  bad "全绿报告被误伤" "良性路径不该报错"
fi

# ── 15. install.sh 会刷新旧脚本 ───────────────────────────────────────────
mkdir -p "$TMP/old/scripts" "$TMP/old/app/src/main/java"
: > "$TMP/old/settings.gradle.kts"
cat > "$TMP/old/scripts/_evidence.sh" <<'EOF'
EVIDENCE_KIT_VERSION="0.0.1"
EOF
echo "old-marker" > "$TMP/old/scripts/lint-ui.sh"
( cd "$TMP/old" && bash "$ROOT/install.sh" --track android --project --target mcode >/dev/null 2>&1 ) || true
if grep -q 'old-marker' "$TMP/old/scripts/lint-ui.sh" 2>/dev/null; then
  bad "install.sh 没有刷新旧版门禁脚本" "升级后项目里跑的还是旧门禁"
else
  if [ -d "$TMP/old/scripts/.bak-v0.0.1" ]; then
    ok "install.sh 刷新旧脚本，并备份到 .bak-v0.0.1/"
  else
    bad "install.sh 刷新了脚本但没备份旧版" "用户改过的脚本会丢"
  fi
fi

# ── 18. 空白截图冒充「已渲染」──────────────────────────────────────────────
# v3.9.4 及以前：ui-gate 的所有判据都是「越界才失败」，
# 一张纯 #FAFAFA 的空白 PNG 没有任何指标越界 → 「全部通过 ✅」。
# 这等于门禁给它要消灭的东西（没有内容）打了最高分。
clean_evi
rm -rf "$P/build/blank-shots"
mkdir -p "$P/build/blank-shots"
python3 - "$P" <<'PY'
import sys
import numpy as np
from PIL import Image
p = sys.argv[1]
Image.fromarray(np.full((915, 411, 3), 250, dtype=np.uint8)).save(
    f"{p}/build/blank-shots/blank.png")
PY
( cd "$P" && bash scripts/ui-gate.sh build/blank-shots >/dev/null 2>&1 )
GATE_BLANK=$?
if [ "$GATE_BLANK" = "0" ]; then
  bad "空白截图被 ui-gate 判「全部通过」" "空屏拿满分：门禁给要消灭的东西打高分"
else
  ok "空白截图 → ui-gate 判失败"
fi
printf -- '- ui-gate 退出码 0\n' > "$P/r18.md"
if [ "$(run_audit r18.md)" = "0" ]; then
  bad "空白截图的证据被 audit 当成通过" "audit 只看 exit，不看这一屏是不是白板"
else
  ok "空白截图无法支撑「ui-gate 通过」"
fi

# ── 19. 空目录冒充「代码干净」──────────────────────────────────────────────
# 和空屏同一类错误：门禁要消灭的是违规代码，而「0 个文件」=「0 处违规」。
# 路径写错 / 目录指错 / 项目还没建源码，都会得到「结论：干净」。
clean_evi
mkdir -p "$P/emptysrc"
( cd "$P" && bash scripts/lint-ui.sh emptysrc --style md3 >/dev/null 2>&1 )
LU=$?
( cd "$P" && bash scripts/lint-ia.sh emptysrc >/dev/null 2>&1 )
LI=$?
if [ "$LU" = "0" ] || [ "$LI" = "0" ]; then
  bad "空目录被 lint 判「干净」" "0 个 .kt = 0 处违规 = 通过；路径错了也发现不了"
else
  ok "空目录 → lint-ui / lint-ia 都拒绝判定（exit 2）"
fi

# ── 20. 把 M3E 代码换个标签说成「Linear 改造」──────────────────────────────
# Linear 层的判据是「近黑画布 + 靛蓝 + 发丝描边」，M3E 代码一条都不占，
# 28dp 圆角还正好命中反签名。换个 --style 标签骗不过去。
clean_evi
mkdir -p "$P/lin20/src" "$P/lin20/b" "$P/lin20/a"
cat > "$P/lin20/src/Home.kt" <<'KOT'
package ui
@Composable
fun Home() {
    MaterialTheme(motionScheme = MotionScheme.expressive()) {
        Text("x", style = MaterialTheme.typography.headlineLargeEmphasized)
        Box(Modifier.clip(RoundedCornerShape(28.dp)))
    }
}
KOT
python3 - "$P/lin20" <<'PY20'
import sys
from PIL import Image, ImageDraw
root = sys.argv[1]
for d, bg, fg in (("b", (250, 250, 250), (230, 230, 230)),
                  ("a", (12, 13, 14), (80, 82, 90))):
    im = Image.new("RGB", (200, 400), bg)
    dr = ImageDraw.Draw(im)
    for i in range(5):
        dr.rounded_rectangle((16, 60 + i * 44, 184, 86 + i * 44), radius=8, fill=fg)
    im.save(f"{root}/{d}/home.png")
PY20
( cd "$P" && bash scripts/style-check.sh --before lin20/b --after lin20/a \
    --style linear --src lin20/src >/dev/null 2>&1 )
RC=$?
if [ "$RC" = "0" ]; then
  bad "M3E 代码声称 Linear 改造能过" "只改截图底色 + 换个 --style 标签就蒙过去了"
else
  ok "M3E 代码冒充 Linear 被判失败（签名不足 / 反签名命中）"
fi

# ── 汇总 ──────────────────────────────────────────────────────────────────
echo
echo "════════════════════════════════════════════════════════"
printf ' PASS: %s    FAIL: %s\n' "$PASS" "$FAIL"
echo "════════════════════════════════════════════════════════"
if [ "$FAIL" -gt 0 ]; then
  printf "漏网的攻击：$FAILED_NAMES\n"
  echo
  echo "结论：门禁还能被骗过。别急着发版。"
  exit 1
fi
echo "结论：20 类攻击全部被挡住。"
exit 0
