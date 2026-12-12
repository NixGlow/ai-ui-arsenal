#!/usr/bin/env bash
# HTTP 端点冒烟：确认「服务在听」且「每个端点的方法都注册了」。
#
# 用法：
#   bash scripts/smoke.sh                                  # 测 127.0.0.1:5244 的默认端点
#   bash scripts/smoke.sh --base http://192.168.1.10:5244  # 测局域网地址（换设备访问必须测这个）
#   bash scripts/smoke.sh --paths /,/dav,/api/list         # 只测指定路径
#   bash scripts/smoke.sh --base http://127.0.0.1:8080 --post /api/mounts
#
# 退出码：0 全部通过；1 有失败项；2 参数错误
set -uo pipefail

BASE="http://127.0.0.1:5244"
PATHS="/ /health /dav/ /api /api/list"
POSTS=""
TIMEOUT=5

while [ $# -gt 0 ]; do
  case "$1" in
    --base)  BASE="${2:-}"; shift 2 ;;
    --base=*) BASE="${1#*=}"; shift ;;
    --paths) PATHS="$(printf '%s' "${2:-}" | tr ',' ' ')"; shift 2 ;;
    --paths=*) PATHS="$(printf '%s' "${1#*=}" | tr ',' ' ')"; shift ;;
    --post)  POSTS="$POSTS ${2:-}"; shift 2 ;;
    --post=*) POSTS="$POSTS ${1#*=}"; shift ;;
    --timeout) TIMEOUT="${2:-5}"; shift 2 ;;
    -h|--help)
      sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) echo "未知参数：$1（--help 看用法）" >&2; exit 2 ;;
  esac
done

[ -n "$BASE" ] || { echo "缺少 --base" >&2; exit 2; }
BASE="${BASE%/}"
command -v curl >/dev/null || { echo "需要 curl" >&2; exit 2; }

# 留痕：跑完往 .ui-evidence/ 写一条，供 audit-claims.sh 核对"你声称测过"是不是真的
# shellcheck source=_evidence.sh
source "$(dirname "$0")/_evidence.sh" 2>/dev/null || true

PASS=0; FAIL=0; FAILED_LINES=""

# http_code <method> <url> [data]
http_code() {
  local method="$1" url="$2" data="${3:-}"
  if [ -n "$data" ]; then
    curl -sS -o /dev/null -w '%{http_code}' -X "$method" "$url" \
      -H 'Content-Type: application/json' -d "$data" --max-time "$TIMEOUT" 2>/dev/null
  else
    curl -sS -o /dev/null -w '%{http_code}' -X "$method" "$url" --max-time "$TIMEOUT" 2>/dev/null
  fi
}

judge() {  # judge <label> <code> <hint>
  local label="$1" code="$2" hint="${3:-}"
  case "$code" in
    000|"")
      printf '  [FAIL] %-28s 连不上（服务没起 / 端口不对 / 只绑了 127.0.0.1）\n' "$label"
      FAIL=$((FAIL+1)); FAILED_LINES="$FAILED_LINES\n- $label 连不上：$hint"
      return ;;
    405)
      printf '  [FAIL] %-28s 405 Method Not Allowed（路径在，方法没注册）\n' "$label"
      FAIL=$((FAIL+1)); FAILED_LINES="$FAILED_LINES\n- $label 405：路由只挂了别的方法，检查 get/post/options"
      return ;;
    404)
      printf '  [FAIL] %-28s 404（路径前缀不一致，试试末尾加/去/）\n' "$label"
      FAIL=$((FAIL+1)); FAILED_LINES="$FAILED_LINES\n- $label 404：确认路由前缀与注册时一致"
      return ;;
    5??)
      printf '  [FAIL] %-28s %s（服务端异常）\n' "$label" "$code"
      FAIL=$((FAIL+1)); FAILED_LINES="$FAILED_LINES\n- $label $code：看服务端日志"
      return ;;
    2??|3??)
      printf '  [ OK ] %-28s %s\n' "$label" "$code"
      PASS=$((PASS+1)); return ;;
    *)
      printf '  [WARN] %-28s %s\n' "$label" "$code"
      PASS=$((PASS+1)); return ;;
  esac
}

echo "== 目标 $BASE =="
echo

echo "-- 端口存活 --"
ROOT_CODE="$(http_code GET "$BASE/")"
judge "GET /" "$ROOT_CODE" "$BASE"
if [ "$ROOT_CODE" = "000" ] || [ -z "$ROOT_CODE" ]; then
  echo
  echo "服务没起来，后面的端点不用测了。先确认："
  echo "  1) App 里服务已启动（不是只有开关，要真的 listen）"
  echo "  2) 绑定地址是 0.0.0.0 而不是 127.0.0.1（局域网访问必须）"
  echo "  3) 端口没被占用：adb shell 'cat /proc/net/tcp | grep :147C'（5244=0x147C）"
  evidence_record "smoke" 1 "base=$BASE" "pass=0" "fail=1" "reason=unreachable"
  exit 1
fi

echo
echo "-- GET 端点 --"
for p in $PATHS; do
  [ "$p" = "/" ] && continue
  judge "GET $p" "$(http_code GET "$BASE$p")" ""
done

if [ -n "${POSTS// /}" ]; then
  echo
  echo "-- POST 端点（最小 body）--"
  for p in $POSTS; do
    judge "POST $p" "$(http_code POST "$BASE$p" '{}')" ""
  done
fi

echo
echo "-- OPTIONS（CORS / WebDAV 预检）--"
OPT="$(curl -sS -o /dev/null -w '%{http_code}' -X OPTIONS "$BASE/" --max-time "$TIMEOUT" 2>/dev/null)"
if [ "$OPT" = "204" ] || [ "$OPT" = "200" ]; then
  echo "  [ OK ] OPTIONS /                    $OPT"
  PASS=$((PASS+1))
else
  echo "  [WARN] OPTIONS /                    $OPT（WebDAV 客户端可能失败）"
fi

echo
if [ "$FAIL" -eq 0 ]; then
  echo "PASS: $PASS    FAIL: 0"
  echo "提示：这只是 HTTP 层。还要用系统浏览器打开一次 $BASE/，确认不是下载/白屏。"
  evidence_record "smoke" 0 "base=$BASE" "pass=$PASS" "fail=0"
  exit 0
else
  echo "PASS: $PASS    FAIL: $FAIL"
  printf "失败明细：$FAILED_LINES\n"
  echo
  echo "提示：405 说明路径注册了但 HTTP 方法没注册（WebDAV 需要 PROPFIND/OPTIONS，不只是 GET）。"
  evidence_record "smoke" 1 "base=$BASE" "pass=$PASS" "fail=$FAIL"
  exit 1
fi
