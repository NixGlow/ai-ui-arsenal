#!/usr/bin/env bash
# AI UI 武器包 v3 —— 安装脚本
#
# 用法：
#   bash install.sh                          # 装到所有检测到的宿主
#   bash install.sh --target claude          # 只装 Claude Code
#   bash install.sh --target mcode           # 只装 MCode / 通用 Agent
#   bash install.sh --track android          # 只装 Android 线
#   bash install.sh --track web              # 只装 Web 线
#   bash install.sh --track both             # 两条线都装（默认）
#   bash install.sh --project                # 装到当前项目（含 designsystem / 脚本）
#   bash install.sh --project --style md3    # 项目用经典 MD3 时（只装 Md3Tokens）
#   bash install.sh --project --style miuix  # 项目用 Miuix 时（只装 MiuixTokens）
#   bash install.sh --project --style linear # Linear 暗色工具风（只装 LinearTokens）
#   bash install.sh --force                  # 覆盖已存在的同名 skill
#   bash install.sh --dry-run                # 只打印将要做什么
#   bash install.sh --help
#
# 设计原则：只复制，不删除；已有文件一律备份或跳过。
# 同名 skill 默认**报错**而不是静默跳过 —— 静默跳过会让你以为装了两套，
# 实际只有先装的那套生效（这正是 v1 的 bug）。

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TRACK="both"
MODE="global"
TARGET="auto"
STYLE_LAYER="m3e"
FORCE=0
DRY_RUN=0

while [ $# -gt 0 ]; do
  case "$1" in
    --track) TRACK="${2:-both}"; shift 2 ;;
    --track=*) TRACK="${1#*=}"; shift ;;
    --target) TARGET="${2:-auto}"; shift 2 ;;
    --target=*) TARGET="${1#*=}"; shift ;;
    --style) STYLE_LAYER="${2:-m3e}"; shift 2 ;;
    --style=*) STYLE_LAYER="${1#*=}"; shift ;;
    --project) MODE="project"; shift ;;
    --force) FORCE=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help)
      cat <<'USAGE'
AI UI 武器包 v3 —— 安装脚本

用法：
  bash install.sh                          # 装到所有检测到的宿主
  bash install.sh --target claude          # 只装 Claude Code (~/.claude/skills)
  bash install.sh --target mcode           # 只装 MCode (.skills/)
  bash install.sh --track android          # 只装 Android 线
  bash install.sh --track web              # 只装 Web 线
  bash install.sh --project                # 装到当前项目（含 designsystem / 脚本）
  bash install.sh --project --style md3    # 经典 MD3 项目（只装 Md3Tokens.kt）
  bash install.sh --project --style miuix  # Miuix 项目（只装 MiuixTokens.kt）
  bash install.sh --project --style linear # Linear 暗色工具风（只装 LinearTokens.kt）
  bash install.sh --force                  # 覆盖已存在的同名 skill
  bash install.sh --dry-run                # 只打印将要做什么
  bash install.sh --help

风格层（只影响 --project 装进项目的 designsystem）：
  m3e    默认。AppTheme / Personality / Type / M3ETokens（material3 1.5+）
  md3    只装 Md3Tokens.kt（material3 1.2–1.4，项目自己用 MaterialTheme）
  miuix  只装 MiuixTokens.kt（MiuixTheme，不装任何 Material 主题）

  装错层会直接编译不过：M3E 的 AppTheme 用了 MotionScheme / MaterialShapes，
  MD3 项目没有这些 API；Miuix 项目混入 MaterialTheme 会被 lint 判 ERROR。

宿主说明：
  claude  ~/.claude/skills/ + ~/.claude/commands/      （Claude Code）
  mcode   .skills/ + .skills/commands/                 （MCode / 通用 Agent）
          MCode 的 skill 同步器读的是工作区 .skills/<name>/SKILL.md，
          所以在工作区里执行时会装到 $PWD/.skills；
          用 MAVIS_SKILLS_DIR=<路径> 可以装到任意位置。
  both    两边都装（默认；自动检测，只装存在的宿主）

设计原则：只复制不删除；已有文件一律备份或跳过；同名 skill 冲突时报错。
USAGE
      exit 0 ;;
    *) echo "未知参数：$1（用 --help 看用法）"; exit 2 ;;
  esac
done

case "$TRACK" in
  both|web|android) ;;
  *) echo "--track 只能是 both / web / android"; exit 2 ;;
esac

case "$TARGET" in
  auto|claude|mcode|both) ;;
  *) echo "--target 只能是 auto / claude / mcode / both"; exit 2 ;;
esac

case "$STYLE_LAYER" in
  m3e|md3|miuix|linear) ;;
  *) echo "--style 只能是 m3e / md3 / miuix / linear（装错层会编译不过）"; exit 2 ;;
esac

# ---------------------------------------------------------------- 宿主解析

# MCode 的 skill 目录：优先当前项目的 .skills/，否则 ~/.mcode/.skills
resolve_mcode_dir() {
  if [ -n "${MAVIS_SKILLS_DIR:-}" ]; then
    echo "$MAVIS_SKILLS_DIR"
    return
  fi
  if [ "$MODE" = "project" ]; then
    echo "$PWD/.skills"
  elif [ -d "$PWD/.skills" ]; then
    echo "$PWD/.skills"
  else
    echo "${MAVIS_CONFIG_DIR:-$HOME/.mavis}/skills"
  fi
}

resolve_claude_dir() {
  if [ "$MODE" = "project" ]; then
    echo "$PWD/.claude"
  else
    echo "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  fi
}

HOSTS=()
case "$TARGET" in
  auto)
    [ "$MODE" = "project" ] && HOSTS=("claude" "mcode")
    if [ "$MODE" != "project" ]; then
      [ -d "${CLAUDE_CONFIG_DIR:-$HOME/.claude}" ] && HOSTS+=("claude")
      [ -d "$PWD/.skills" ] || [ -d "${MAVIS_CONFIG_DIR:-$HOME/.mavis}" ] && HOSTS+=("mcode")
    fi
    # 一个宿主都探测不到时，默认装到 MCode 目录（写权限最宽松）
    [ ${#HOSTS[@]} -eq 0 ] && HOSTS=("mcode")
    ;;
  claude) HOSTS=("claude") ;;
  mcode)  HOSTS=("mcode") ;;
  both)   HOSTS=("claude" "mcode") ;;
esac

# 去重（不用 mapfile：macOS 自带的 bash 3.2 没有这个内建命令）
HOSTS_DEDUP="$(printf '%s\n' "${HOSTS[@]}" | sort -u)"
HOSTS=()
while IFS= read -r _h; do
  if [ -n "$_h" ]; then HOSTS+=("$_h"); fi
done <<< "$HOSTS_DEDUP"

# ---------------------------------------------------------------- 冲突收集

CONFLICTS=()

check_conflict() {  # check_conflict <目标skills目录> <skill名> <来源路径>
  local dest="$1" name="$2" src="$3"
  if [ -e "$dest/$name" ]; then
    CONFLICTS+=("$dest/$name|$src")
  fi
}

# 先把所有要装的 skill 名字收集起来，一次性检查冲突
SKILL_SRC_DIRS=("$ROOT/core/skills")   # 通用层两条线都装
if [ "$TRACK" = "web" ] || [ "$TRACK" = "both" ]; then
  SKILL_SRC_DIRS+=("$ROOT/web/skills")
fi
if [ "$TRACK" = "android" ] || [ "$TRACK" = "both" ]; then
  SKILL_SRC_DIRS+=("$ROOT/android/skills")
fi

for host in "${HOSTS[@]}"; do
  if [ "$host" = "claude" ]; then
    BASE="$(resolve_claude_dir)"
    SKILLS_DIR="$BASE/skills"
    COMMANDS_DIR="$BASE/commands"
  else
    BASE="$(resolve_mcode_dir)"
    SKILLS_DIR="$BASE"
    COMMANDS_DIR="$(dirname "$BASE")/commands"
  fi

  for srcdir in "${SKILL_SRC_DIRS[@]}"; do
    [ -d "$srcdir" ] || continue
    for d in "$srcdir"/*/; do
      [ -d "$d" ] || continue
      check_conflict "$SKILLS_DIR" "$(basename "$d")" "$d"
    done
  done
done

if [ ${#CONFLICTS[@]} -gt 0 ] && [ "$FORCE" -ne 1 ]; then
  echo ""
  echo "════════════════════════════════════════════════════════════"
  echo "冲突：以下 skill 已存在，默认不覆盖。"
  echo ""
  for c in "${CONFLICTS[@]}"; do
    existing="${c%%|*}"
    incoming="${c##*|}"
    echo "  skill 名：$(basename "$existing")"
    echo "    现有：$existing"
    echo "    将装：$incoming"
    echo ""
  done
  echo "════════════════════════════════════════════════════════════"
  echo "两种处理方式："
  echo "  1) 加 --force 覆盖现有版本"
  echo "  2) 先手动删除上面列出的目录，再重跑"
  echo ""
  echo "（v1 的行为是静默跳过，导致「以为装了两套、实际只用了一套」。）"
  exit 1
fi

# ---------------------------------------------------------------- 拷贝

copy_skills() {  # copy_skills <源skills目录> <目标skills目录>
  local src="$1" dest="$2"
  [ -d "$src" ] || return 0
  for d in "$src"/*/; do
    [ -d "$d" ] || continue
    local name; name="$(basename "$d")"
    if [ -e "$dest/$name" ]; then
      if [ "$FORCE" -ne 1 ]; then
        echo "    = $name（已存在，跳过）"
        continue
      fi
      if [ "$DRY_RUN" -eq 1 ]; then echo "    + $name（覆盖）"; continue; fi
      rm -rf "$dest/$name"
      cp -R "$d" "$dest/$name"
      echo "    + $name（覆盖）"
    else
      if [ "$DRY_RUN" -eq 1 ]; then echo "    + $name"; continue; fi
      cp -R "$d" "$dest/$name"
      echo "    + $name"
    fi
  done
}

copy_commands() {  # copy_commands <源commands目录> <目标commands目录>
  local src="$1" dest="$2"
  [ -d "$src" ] || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "    + $(ls "$src" | tr '\n' ' ')"
    return 0
  fi
  mkdir -p "$dest"
  local f name msg
  msg=""
  for f in "$src"/*.md; do
    [ -f "$f" ] || continue
    name="$(basename "$f")"
    if [ -f "$dest/$name" ]; then
      # 命令是用户会改的文件（加自己的参数、改流程），不能静默覆盖。
      # 内容相同就跳过；不同则先备份再覆盖——与"已有文件一律备份或跳过"对齐。
      if cmp -s "$f" "$dest/$name"; then
        msg="$msg =$name"
        continue
      fi
      cp "$dest/$name" "$dest/$name.bak.$(date +%Y%m%d%H%M%S)"
      msg="$msg ~$name(已备份)"
    fi
    cp "$f" "$dest/$name"
    msg="$msg +$name"
  done
  [ -n "$msg" ] && echo "    $msg"
}

# ---------------------------------------------------------------- designsystem 分层
#
# v3.7：designsystem 不是"一套通吃"。
#   AppTheme.kt / Personality.kt / Type.kt 用了 MotionScheme / MaterialShapes /
#   ExperimentalMaterial3ExpressiveApi —— 只有 material3 1.5+ 的 M3E 项目能编译。
#   把它们装进 MD3（1.2–1.4）或 Miuix 项目，就是"装完即编译不过"，
#   而且 lint 会把 kit 自己装的 Token 层判成混搭 ERROR。
#
# 所以 --project 必须按 --style 只装该层能编译的文件。

layer_files() {   # 该风格层要装的文件名
  case "$STYLE_LAYER" in
    m3e)   echo "AppTheme.kt Personality.kt M3ETokens.kt Type.kt personality-api.md theme-system.md" ;;
    md3)   echo "Md3Tokens.kt theme-system.md" ;;
    miuix) echo "MiuixTokens.kt theme-system.md" ;;
    linear) echo "LinearTokens.kt theme-system.md" ;;
  esac
}

layer_src() {     # 文件名 → 源路径
  case "$1" in
    MiuixTokens.kt) echo "$ROOT/android/skills/miuix-ui/references/MiuixTokens.kt" ;;
    *)              echo "$ROOT/android/designsystem/$1" ;;
  esac
}

layer_foreign() { # 不属于该层、但会让编译/lint 失败的文件
  case "$STYLE_LAYER" in
    md3)    echo "AppTheme.kt Personality.kt M3ETokens.kt Type.kt LinearTokens.kt" ;;
    miuix)  echo "AppTheme.kt Personality.kt M3ETokens.kt Type.kt Md3Tokens.kt LinearTokens.kt" ;;
    m3e)    echo "Md3Tokens.kt LinearTokens.kt" ;;
    linear) echo "AppTheme.kt Personality.kt M3ETokens.kt Type.kt Md3Tokens.kt MiuixTokens.kt" ;;
  esac
}

install_designsystem() {
  local f src dst foreign found
  echo "     风格层：$STYLE_LAYER"

  if [ "$DRY_RUN" -eq 0 ]; then mkdir -p "$DEST_DESIGN"; fi

  for f in $(layer_files); do
    src="$(layer_src "$f")"
    dst="$DEST_DESIGN/$f"
    if [ ! -f "$src" ]; then
      echo "     ! 缺源文件 $f（包不完整，请重新解压）"
      continue
    fi
    if [ -f "$dst" ]; then
      if cmp -s "$src" "$dst"; then
        echo "     = $f（已是最新）"
      else
        echo "     = $f（已存在，保留你的版本）"
      fi
      continue
    fi
    if [ "$DRY_RUN" -eq 0 ]; then cp "$src" "$dst"; fi
    echo "     + $f"
  done

  # 旧版本（≤v3.6）不区分风格层，只装过 M3E 全套。
  # 换成 md3 / miuix 后这些文件还在 → 编译不过 + lint 报混搭。必须显式提醒。
  found=""
  for foreign in $(layer_foreign); do
    [ -f "$DEST_DESIGN/$foreign" ] && found="$found $foreign"
  done
  if [ -n "$found" ]; then
    echo "     ⚠️ 这些文件不属于 $STYLE_LAYER 层，会编译不过 / 被 lint 判混搭："
    echo "        $found"
    echo "        （install 只复制不删除；确认无用后手动移走）"
  fi
}

install_for_host() {  # install_for_host <host>
  local host="$1"
  local BASE SKILLS_DIR COMMANDS_DIR
  # v3.9.2：项目级资源（designsystem / reference / scripts / CLAUDE.md）与宿主无关，
  # 只在第一个宿主时装一次。之前写在按宿主循环的函数里，装两个宿主就会
  # 把同样的东西装两遍、打印两遍（第二遍全是「已存在，跳过」）。
  #
  # 注意：不能靠临时改 MODE 来跳过——resolve_mcode_dir 也读 MODE，
  # 改了会把技能装到全局 ~/.mavis/skills，而不是项目的 .skills/。
  # 用一个独立开关只影响「项目资源」那几段。
  local SKIP_PROJECT=0
  if [ "$host" != "${HOSTS[0]}" ] && [ "$MODE" = "project" ]; then
    SKIP_PROJECT=1
  fi
  if [ "$host" = "claude" ]; then
    BASE="$(resolve_claude_dir)"
    SKILLS_DIR="$BASE/skills"
    COMMANDS_DIR="$BASE/commands"
  else
    BASE="$(resolve_mcode_dir)"
    SKILLS_DIR="$BASE"
    # v3.9 修正：.skills/ 只放技能。命令必须放到宿主读的命令目录（项目根 commands/）。
    # 装进 .skills/commands 等于丢进黑洞：宿主不扫，还会被当成"没有 SKILL.md 的坏技能"。
    COMMANDS_DIR="$(dirname "$BASE")/commands"
  fi

  echo ""
  echo "── 宿主：$host"
  echo "   skill 目录：$SKILLS_DIR"

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$SKILLS_DIR" "$COMMANDS_DIR"
  fi

  echo "   [通用层]"
  copy_skills "$ROOT/core/skills" "$SKILLS_DIR"

  if [ "$TRACK" = "web" ] || [ "$TRACK" = "both" ]; then
    echo "   [Web 层]"
    copy_skills "$ROOT/web/skills" "$SKILLS_DIR"
    copy_commands "$ROOT/web/commands" "$COMMANDS_DIR"

    # MCP 配置：不同宿主读的位置不一样，不能一律往 skills 目录里丢。
    # v3.0 把 .mcp.json 写到 skills 目录，对 MCode 是无效投放，
    # 但仍然打印"+ 5 个 MCP"，让人以为装上了。
    #   claude → $BASE/.mcp.json（Claude Code 读 ~/.claude/.mcp.json）
    #   mcode  → 项目根 .mcp.json；全局模式不乱写用户目录，只给指引
    if [ "$DRY_RUN" -eq 0 ]; then
      if [ "$host" = "claude" ]; then
        MCP_DEST="$BASE/.mcp.json"
      elif [ "$MODE" = "project" ] && [ "$SKIP_PROJECT" = "0" ]; then
        MCP_DEST="$PWD/.mcp.json"
      else
        MCP_DEST=""
      fi
      if [ -n "$MCP_DEST" ]; then
        if [ -f "$MCP_DEST" ]; then
          cp "$MCP_DEST" "$MCP_DEST.bak.$(date +%Y%m%d%H%M%S)"
          echo "     已备份原 .mcp.json"
        fi
        cp "$ROOT/web/.mcp.json" "$MCP_DEST"
        echo "     + .mcp.json → $MCP_DEST（5 个 MCP）"
        echo "       ⚠️ 装完请确认宿主真的读到了它（重启工具，问它「有哪些 MCP」）"
      elif [ "$SKIP_PROJECT" = "0" ]; then
        echo "     ! MCode 全局模式：MCP 配置要放到宿主实际读取的位置"
        echo "       手动放置：cp $ROOT/web/.mcp.json <MCode 配置目录>/.mcp.json"
        echo "       或在项目根放 .mcp.json 后重跑一次 --project"
      fi
    fi
  fi

  if [ "$TRACK" = "android" ] || [ "$TRACK" = "both" ]; then
    echo "   [Android 层]"
    copy_skills "$ROOT/android/skills" "$SKILLS_DIR"
    copy_commands "$ROOT/android/commands" "$COMMANDS_DIR"

    if [ "$SKIP_PROJECT" = "1" ]; then
      : # 项目级资源与宿主无关，已由第一个宿主装过，不重复装也不重复打印

    elif [ "$MODE" = "project" ]; then
      # Android Studio 的 Agent Mode 认 .agent/skills
      if [ "$DRY_RUN" -eq 0 ]; then
        mkdir -p "$DEST_AGENT"
        # 悬空软链（指向已删除的 .claude/skills）会让下面的 ln 失败、cp 也进不去。
        if [ -L "$DEST_AGENT/skills" ] && [ ! -e "$DEST_AGENT/skills" ]; then
          rm -f "$DEST_AGENT/skills"
        fi
        if [ ! -e "$DEST_AGENT/skills" ]; then
          # 用绝对路径：项目模式可能只装 mcode（skills 在 .skills/），
          # v3.6 及更早固定链到 ../.claude/skills，会留下悬空软链。
          ln -s "$SKILLS_DIR" "$DEST_AGENT/skills" 2>/dev/null \
            || cp -R "$SKILLS_DIR" "$DEST_AGENT/skills"
          echo "     + .agent/skills → $SKILLS_DIR（供 Android Studio 识别）"
        fi
      fi

      install_designsystem
      echo "     → 装完把 designsystem/ 移到 ui/designsystem/ 并改 package"

      # 视觉方向模板 + 靶子参考图。
      # v3.0 从没装过 templates/，导致 android-design-direction 让 AI 去用
      # DESIGN.md.template 时根本找不到文件，靶子层装完即断。
      if [ ! -f "$DEST_DESIGN_MD" ]; then
        if [ "$DRY_RUN" -eq 0 ]; then
          cp "$ROOT/templates/DESIGN.md.template" "$DEST_DESIGN_MD"
        fi
        echo "     + DESIGN.md.template（视觉方向模板）"
      else
        echo "     = DESIGN.md.template 已存在，跳过"
      fi

      if [ ! -d "$DEST_REFERENCE" ]; then
        if [ "$DRY_RUN" -eq 0 ]; then
          mkdir -p "$DEST_REFERENCE"
          # 用 cp -R：reference/ 下有 extra/ 子目录（第二层参考图），
          # 不带 -R 会被静默漏掉。
          cp -R "$ROOT/templates/reference/"* "$DEST_REFERENCE"/ 2>/dev/null || true
        fi
        echo "     + reference/（靶子参考图 ${REF_COUNT} 张 + SOURCES.md）"
      else
        echo "     = reference/ 已存在，跳过（你可以在里面替换成自己的图）"
      fi

      if [ ! -f "$DEST_SCRIPTS/lint-ui.sh" ]; then
        if [ "$DRY_RUN" -eq 0 ]; then
          mkdir -p "$DEST_SCRIPTS"
          for _f in lint-ia.sh ia_check.py style-check.sh style_check.py lint-ui.sh \
                    ui-render.sh ui-gate.sh measure.py test_measure.py smoke.sh \
                    thumb.py target-check.sh \
                    _evidence.sh audit-claims.sh doctor.sh gate-all.sh build-check.sh; do
            cp "$ROOT/android/scripts/$_f" "$DEST_SCRIPTS/$_f"
          done
          chmod +x "$DEST_SCRIPTS"/*.sh
          chmod +x "$DEST_SCRIPTS"/ia_check.py "$DEST_SCRIPTS"/style_check.py "$DEST_SCRIPTS"/thumb.py
        fi
        echo "     + scripts/（lint-ia / lint-ui / style-check / ui-gate / gate-all / smoke / build-check / doctor / audit-claims / measure / thumb / target-check）"
      else
        echo "     = scripts/ 已存在"
        # v3.9.4 关键修复：以前这里只「补装缺失的」，已存在的脚本永不更新。
        # 后果是门禁本身修好了，但装进项目里的还是旧版 —— 修了等于没修。
        # 现在按 _evidence.sh 的版本号判断，版本不同就把旧脚本备份后整体覆盖。
        _dest_ver="$(sed -n 's/^EVIDENCE_KIT_VERSION="\([^"]*\)".*/\1/p' "$DEST_SCRIPTS/_evidence.sh" 2>/dev/null | head -1)"
        _src_ver="$(sed -n 's/^EVIDENCE_KIT_VERSION="\([^"]*\)".*/\1/p' "$ROOT/android/scripts/_evidence.sh" 2>/dev/null | head -1)"
        _refresh=0
        if [ -n "$_dest_ver" ] && [ -n "$_src_ver" ] && [ "$_dest_ver" != "$_src_ver" ]; then
          _refresh=1
        fi
        if [ "$DRY_RUN" -eq 0 ] && [ "$_refresh" -eq 1 ]; then
          _bak="$DEST_SCRIPTS/.bak-v$_dest_ver"
          mkdir -p "$_bak"
          for _f in lint-ia.sh ia_check.py lint-ui.sh style-check.sh style_check.py \
                    ui-gate.sh measure.py smoke.sh _evidence.sh audit-claims.sh doctor.sh \
                    ui-render.sh gate-all.sh build-check.sh thumb.py target-check.sh; do
            if [ -f "$DEST_SCRIPTS/$_f" ]; then
              cp "$DEST_SCRIPTS/$_f" "$_bak/$_f"
            fi
          done
          echo "     ~ 门禁脚本 v$_dest_ver → v$_src_ver（旧版备份在 scripts/.bak-v$_dest_ver/）"
        fi
        if [ "$DRY_RUN" -eq 0 ]; then
          for _new in smoke.sh _evidence.sh audit-claims.sh doctor.sh lint-ia.sh ia_check.py \
                      style-check.sh style_check.py gate-all.sh build-check.sh \
                      thumb.py target-check.sh; do
            if [ ! -f "$DEST_SCRIPTS/$_new" ] || [ "$_refresh" -eq 1 ]; then
              cp "$ROOT/android/scripts/$_new" "$DEST_SCRIPTS/$_new"
              chmod +x "$DEST_SCRIPTS/$_new"
              if [ "$_refresh" -eq 0 ]; then
                echo "     + scripts/$_new（补装）"
              fi
            fi
          done
          if [ "$_refresh" -eq 1 ]; then
            for _old in lint-ui.sh ui-gate.sh measure.py ui-render.sh test_measure.py; do
              if [ -f "$ROOT/android/scripts/$_old" ]; then
                cp "$ROOT/android/scripts/$_old" "$DEST_SCRIPTS/$_old"
              fi
            done
            chmod +x "$DEST_SCRIPTS"/*.sh
            echo "     ~ 全部门禁脚本已更新到 v$_src_ver"
          fi
        fi
      fi

    else
      echo "     ! 全局模式不装 designsystem / 脚本，请在项目里用 --project 再跑一次"
    fi
  fi

  # CLAUDE.md —— 一个项目只能有一份约定，按主线选：
  #   android / both → Android（本 kit 主线）；web → Web
  #
  # v3.6 及更早的两个 bug：
  #   1) Web 块先写 CLAUDE.md，Android 块再因"已存在"静默跳过 ——
  #      both + project 装完，Android 的约定根本没进去，还没提示。
  #   2) 项目模式下写到了 .claude/CLAUDE.md（甚至 .skills/CLAUDE.md），
  #      Claude Code 的项目记忆读的是项目根 ./CLAUDE.md，等于没装。
  if [ "$MODE" = "project" ]; then
    CLAUDE_DEST="$PWD/CLAUDE.md"
  else
    CLAUDE_DEST=""
  fi

  echo "   [CLAUDE.md]"
  if [ "$SKIP_PROJECT" = "1" ]; then
    : # 同上：CLAUDE.md 是项目文件，第一个宿主已经写过
  elif [ -z "$CLAUDE_DEST" ]; then
    # 全局模式不该把"项目约定"塞进 ~/.claude/CLAUDE.md（会污染所有项目）。
    echo "     ! 全局模式不写 CLAUDE.md（它是项目约定）；在项目里用 --project 装"
  elif [ "$DRY_RUN" -eq 1 ]; then
    echo "     + $CLAUDE_DEST（$CLAUDE_NAME 模板，已有则跳过）"
  elif [ -f "$CLAUDE_DEST" ]; then
    echo "     = $CLAUDE_DEST 已存在，跳过（$CLAUDE_NAME 模板未写入）"
  else
    cp "$CLAUDE_SRC" "$CLAUDE_DEST"
    echo "     + $CLAUDE_DEST（$CLAUDE_NAME 模板）"
  fi
}

# 项目模式下的额外路径
DEST_AGENT="$PWD/.agent"
DEST_DESIGN="$PWD/designsystem"
DEST_SCRIPTS="$PWD/scripts"
DEST_DESIGN_MD="$PWD/DESIGN.md.template"
DEST_REFERENCE="$PWD/reference"
# 递归统计（含 extra/ 子目录）——顶层只有 3 张主靶子，extra/ 里还有 6 张
REF_COUNT="$(find "$ROOT/templates/reference/" -type f 2>/dev/null | grep -ciE '\.(png|jpg|jpeg)$' || echo 0)"

# CLAUDE.md 模板按主线选（both → Android，本 kit 主线）
if [ "$TRACK" = "web" ]; then
  CLAUDE_SRC="$ROOT/web/CLAUDE.md"; CLAUDE_NAME="Web"
else
  CLAUDE_SRC="$ROOT/android/CLAUDE.md"; CLAUDE_NAME="Android"
fi

if [ "$DRY_RUN" -eq 1 ]; then
  echo "== DRY RUN：不会写入任何文件 =="
fi

for host in "${HOSTS[@]}"; do
  install_for_host "$host"
done

cat <<'EOF'

────────────────────────────────────────
装完还有三件事，不做等于白装：

1. 改 CLAUDE.md。特别是 Android 的"风格层"那一行——
   M3E / MD3 / Miuix 只能留一个，混用会出现双层主题/弹层宿主。

2. Web 线路需要 21st.dev 的 key：
     export TWENTY_FIRST_API_KEY=你的key
   MCP 每个都吃上下文，日常只留 shadcn + context7。

3. 重启工具，确认 skill 已加载（问一句"你现在有哪些 skill"）。

Android 额外步骤：
   mv designsystem app/src/main/java/<你的包名>/ui/designsystem
   然后把文件里的 package 改成对应包名。

   装进去的文件取决于 --style（默认 m3e）：
     m3e    AppTheme / Personality / Type / M3ETokens
     md3    只有 Md3Tokens（主题入口用项目自己的 MaterialTheme）
     miuix  只有 MiuixTokens（主题入口用 MiuixTheme）
   装错层会编译不过——MD3 没有 MotionScheme，Miuix 不该出现 MaterialTheme。

   项目里还需要一份 DESIGN.md（视觉方向）与 reference/ 参考图：
   这是 v2 引入、v3 强化为「人格五件套」的"靶子"层。
   跑 android-design-direction skill 生成，或手动照项目根的 DESIGN.md.template 写。
   项目根的 reference/ 已放好靶子参考图（可随时替换成你自己的）。
EOF
