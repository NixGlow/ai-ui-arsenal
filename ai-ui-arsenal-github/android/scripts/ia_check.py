#!/usr/bin/env python3
"""
ia_check.py —— 信息架构静态检查（被 lint-ia.sh 调用，也可单独跑）

为什么需要这一层：
  lint-ui 查「API 怎么写」，ui-gate 查「像素长什么样」，中间那层
  「这个页面该不该存在、这个入口该不该在这里」一直是零机器检查。
  而结构错了返工成本最高：视觉不对改一天，结构不对要重做。

只做静态分析：不编译、不运行、不需要设备、不需要截图。

检查项：
  IA-1  同一屏被挂到 ≥2 个路由（页面重复）
  IA-2  设置页里出现跳转入口（设置页只放配置）
  IA-3  单击直接触发重操作（download / delete / remove …）
  IA-4  死路由：定义了却没人能走到
  IA-5  导航深度 ≥3（约定：tab 一级 → 详情二级）

用法：
  python3 ia_check.py <源码目录> [--max-depth 2] [--json]

退出码：0 无 ERROR；1 有 ERROR；2 参数错误
最后一行固定输出机器可读摘要：
  IA_SUMMARY errors=N warns=M routes=R screens=S
"""
from __future__ import annotations

import argparse
import bisect
import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

# ------------------------------------------------------------------ 词法

# 同一份源码要出两份等长文本（偏移通用，行号能对回原文）：
#   clean  —— 注释清空，字符串**原样保留**。路由名、navigate 目标都在字符串里，
#             抹掉就什么也解析不出来。
#   struct —— 注释 + 字符串一起清空。括号配对、函数体定位、调用检测必须用它，
#             否则字符串里的 "{" 或 "download(" 会把结构搅乱。
def make_clean(src: str, keep_strings: bool = True) -> str:
    out = list(src)
    n = len(src)
    i = 0
    while i < n:
        c = src[i]
        # 行注释
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            j = i
            while j < n and src[j] != "\n":
                out[j] = " "
                j += 1
            i = j
            continue
        # 块注释（Kotlin 支持嵌套）
        if c == "/" and i + 1 < n and src[i + 1] == "*":
            depth = 1
            j = i + 2
            out[i] = out[i + 1] = " "
            while j < n and depth > 0:
                if src[j] == "/" and j + 1 < n and src[j + 1] == "*":
                    depth += 1
                    out[j] = out[j + 1] = " "
                    j += 2
                    continue
                if src[j] == "*" and j + 1 < n and src[j + 1] == "/":
                    depth -= 1
                    out[j] = out[j + 1] = " "
                    j += 2
                    continue
                if src[j] != "\n":
                    out[j] = " "
                j += 1
            i = j
            continue
        # 三引号字符串
        if src.startswith('"""', i):
            j = i + 3
            if not keep_strings:
                out[i] = out[i + 1] = out[i + 2] = " "
            while j < n and not src.startswith('"""', j):
                if not keep_strings and src[j] != "\n":
                    out[j] = " "
                j += 1
            if not keep_strings:
                for k in range(j, min(j + 3, n)):
                    out[k] = " "
            i = j + 3
            continue
        # 普通字符串（支持 ${} 里嵌套，粗略处理）
        if c == '"':
            j = i + 1
            if not keep_strings:
                out[i] = " "
            while j < n:
                if src[j] == "\\":
                    if not keep_strings:
                        out[j] = " "
                        if j + 1 < n and src[j + 1] != "\n":
                            out[j + 1] = " "
                    j += 2
                    continue
                if src[j] == '"':
                    if not keep_strings:
                        out[j] = " "
                    j += 1
                    break
                if not keep_strings and src[j] != "\n":
                    out[j] = " "
                j += 1
            i = j
            continue
        # 字符字面量
        if c == "'":
            j = i + 1
            out[i] = " "
            while j < n and j < i + 6:
                if src[j] == "\\":
                    out[j] = " "
                    if j + 1 < n:
                        out[j + 1] = " "
                    j += 2
                    continue
                if src[j] == "'":
                    out[j] = " "
                    j += 1
                    break
                out[j] = " "
                j += 1
            i = j
            continue
        i += 1
    return "".join(out)


def match_brace(clean: str, open_idx: int) -> int:
    """从 '{' 找到配对的 '}'，返回其下标；找不到返回 -1。"""
    depth = 0
    for i in range(open_idx, len(clean)):
        if clean[i] == "{":
            depth += 1
        elif clean[i] == "}":
            depth -= 1
            if depth == 0:
                return i
    return -1


def skip_args(s: str, start: int) -> int:
    """跳过 destination 的参数表，返回函数体 '{' 之前的位置。

    v3.9.4 修复：`composable("detail/{id}", arguments = listOf(navArgument("id") { … })) {`
    里，route 名后面还有一整段参数表，其中 navArgument 自带 lambda。
    旧实现直接 struct.find("{", m.end()) 会抓到 navArgument 的 '{'，
    把 route 的函数体截成那个小 lambda —— 结果是 route→Screen 解析失败，
    IA-1（同屏多入口）在这一类路由上完全失效。
    """
    depth = 0
    i = start
    n = len(s)
    while i < n:
        c = s[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth < 0:          # 走完了 destination 自己的参数表
                return i + 1
        elif c == "{" and depth == 0:   # 没有参数表，直接进了函数体
            return i
        elif c == ";" and depth == 0:
            return i
        i += 1
    return start


class LineIndex:
    def __init__(self, src: str):
        self.starts = [0]
        for i, ch in enumerate(src):
            if ch == "\n":
                self.starts.append(i + 1)

    def line_of(self, offset: int) -> int:
        return bisect.bisect_right(self.starts, offset)


# ------------------------------------------------------------------ 结构

@dataclass
class Screen:
    name: str
    file: str
    line: int
    start: int          # 函数体 '{' 的下标
    end: int            # 配对 '}' 的下标


@dataclass
class Route:
    name: str
    file: str
    line: int
    start: int
    end: int
    screen: str | None = None


@dataclass
class FileInfo:
    path: Path
    rel: str
    src: str
    clean: str          # 注释清空、字符串保留（读路由名用）
    struct: str         # 注释 + 字符串都清空（配对括号用）
    idx: LineIndex
    screens: list[Screen] = field(default_factory=list)
    routes: list[Route] = field(default_factory=list)
    nav_calls: list[tuple[str, int]] = field(default_factory=list)   # (target, offset)


RE_FUN = re.compile(r"\bfun\s+(?:<[^>]*>\s*)?([A-Za-z_]\w*)\s*\(")
RE_COMPOSABLE = re.compile(r"@Composable\b")
RE_DEST = re.compile(
    r"\b(?:composable|dialog|bottomSheet|navigation)\s*(?:<([^>]+)>)?\s*\(\s*(?:\"([^\"]+)\")?"
)
RE_NAV = re.compile(
    r"\bnavigate\s*\(\s*(?:route\s*=\s*)?(?:\"([^\"]+)\"|([A-Za-z_][\w.]*))"
)
RE_START = re.compile(r"\bstartDestination\s*=\s*(?:\"([^\"]+)\"|([A-Za-z_][\w.]*))")
RE_SCREEN_CALL = re.compile(r"\b([A-Z]\w*)\s*\(")
RE_CLICKABLE = re.compile(r"\.\s*(?:clickable|combinedClickable)\s*(?:\([^)]*\))?\s*\{")
RE_ONCLICK = re.compile(r"\bonClick\s*=\s*\{")
# 显式按钮的 onClick 是「明确的动作入口」，点它就是干活，不算「单击语义越界」。
# 只有列表项 / 卡片的整体点击才该走详情页。
BUTTON_HOST = re.compile(
    r"\b(Button|IconButton|TextButton|OutlinedButton|ElevatedButton|FilledButton|"
    r"FilledTonalButton|FilledIconButton|OutlinedIconButton|IconToggleButton|"
    r"FloatingActionButton|ExtendedFloatingActionButton)\s*\(\s*$"
)
RE_HEAVY = re.compile(
    r"\b(download|remove|delete|trash|purge|upload|uninstall|format\w*)\s*\(",
    re.IGNORECASE,
)


def click_bodies(fi: "FileInfo") -> list[tuple[int, int]]:
    """收集「列表项整体被点」的 lambda 区间；显式按钮的 onClick 排除在外。
    返回 (lambda '{' 下标, 配对 '}' 下标)。"""
    spans: list[tuple[int, int]] = []
    for m in RE_CLICKABLE.finditer(fi.struct):
        brace = fi.struct.find("{", m.start())
        end = match_brace(fi.struct, brace) if brace >= 0 else -1
        if brace >= 0 and end > brace:
            spans.append((brace, end))
    for m in RE_ONCLICK.finditer(fi.struct):
        before = fi.struct[max(0, m.start() - 300):m.start()]
        host = None
        for hm in re.finditer(r"\b([A-Z]\w*)\s*\(\s*$", before):
            host = hm.group(1)
        if host and BUTTON_HOST.match(host + "("):
            continue
        brace = fi.struct.find("{", m.start())
        end = match_brace(fi.struct, brace) if brace >= 0 else -1
        if brace >= 0 and end > brace:
            spans.append((brace, end))
    return spans

SETTINGS_HINT = re.compile(r"(settings|preference|config)", re.IGNORECASE)
# 设置页里跳这些是正当的（关于/许可/隐私/帮助），不算「嵌套入口」
SETTINGS_OK = re.compile(r"(about|licen[cs]e|privacy|terms|help|debug|oss)", re.IGNORECASE)


def parse_file(path: Path, root: Path) -> FileInfo:
    src = path.read_text(encoding="utf-8", errors="replace")
    clean = make_clean(src, keep_strings=True)
    struct = make_clean(src, keep_strings=False)
    info = FileInfo(path=path, rel=str(path.relative_to(root)), src=src, clean=clean,
                    struct=struct, idx=LineIndex(src))

    # @Composable fun Xxx(...) { ... }
    for m in RE_COMPOSABLE.finditer(struct):
        fm = RE_FUN.search(struct, m.end())
        if not fm:
            continue
        name = fm.group(1)
        # 找到参数表结束后的第一个 '{'
        p = struct.find("(", fm.start())
        depth = 0
        i = p
        while i < len(struct):
            if struct[i] == "(":
                depth += 1
            elif struct[i] == ")":
                depth -= 1
                if depth == 0:
                    break
            i += 1
        brace = struct.find("{", i)
        if brace < 0:
            continue
        end = match_brace(struct, brace)
        if end < 0:
            continue
        # 只把大写开头的当作「屏」（Compose 约定）；私有小写组件跳过
        if not name[0].isupper():
            continue
        info.screens.append(Screen(name=name, file=info.rel,
                                   line=info.idx.line_of(fm.start()),
                                   start=brace, end=end))

    # composable("route") { ... }
    # 在 clean 上匹配（要拿字符串里的路由名），括号仍在 struct 上配对
    for m in RE_DEST.finditer(clean):
        route_name = m.group(2)
        if not route_name and m.group(1):
            route_name = m.group(1).strip()
        if not route_name:
            continue
        # v3.9.4：先跳过参数表（arguments = listOf(...)），再找函数体的 '{'
        brace = skip_args(struct, m.end())
        if brace >= len(struct) or struct[brace] != "{":
            brace = struct.find("{", brace)
        if brace < 0:
            continue
        # 确保 '{' 和 destination 之间没有分号或另一个语句
        seg = struct[m.end():brace]
        if ";" in seg or len(seg) > 400:
            continue
        end = match_brace(struct, brace)
        if end < 0:
            continue
        info.routes.append(Route(name=route_name, file=info.rel,
                                 line=info.idx.line_of(m.start()),
                                 start=brace, end=end))

    # navigate("x") / navigate(Route.X)
    for m in RE_NAV.finditer(clean):
        tgt = m.group(1) or m.group(2)
        if tgt:
            info.nav_calls.append((tgt.strip(), m.start()))

    return info


def norm_route(t: str) -> str:
    """把 navigate(Route.Files) / "files" / Route.Files.route 归一成可比较的名字。"""
    t = t.strip()
    if "." in t:
        t = t.split(".")[-1]
    t = t.strip('"')
    return t.lower().replace("route", "").strip("_") or t.lower()


# v3.9.4 修复：带路径参数的路由（detail/{id}）永远是死路由的误报。
# 实测：navigate("detail/$id") 正确指向 composable("detail/{id}")，
# 但旧版拿字符串直接比，两边不相等，于是这条例最常用的路由被判「没人走得进去」。
# 结果是 IA-4 满屏误报，用的人学会了忽略它 —— 门禁等于关掉。
_PARAM = re.compile(r"\{[^}]*\}|\$[A-Za-z_][\w.]*")


def route_segments(t: str) -> list[str]:
    """把路由归一成段列表，参数位统一成 '*'。"""
    t = t.strip().strip('"')
    if "." in t and "/" not in t:      # Route.Files / Route.Files.route
        t = t.split(".")[-1]
    t = t.replace("route=", "")
    t = _PARAM.sub("*", t)
    return [s for s in t.strip("/").split("/") if s]


def route_matches(pattern: str, target: str) -> bool:
    """路由模板与跳转目标是否指向同一处：段数相等，静态段相等，参数段通配。"""
    a, b = route_segments(pattern), route_segments(target)
    if not a or len(a) != len(b):
        return False
    for x, y in zip(a, b):
        if x == "*" or y == "*":
            continue
        if x.lower() != y.lower():
            return False
    return True


def find_route(target: str, routes: dict[str, "Route"]) -> str | None:
    """把 navigate 的目标解析成真实存在的路由名。先按路由模板匹配，再退回名字归一。"""
    for name in routes:
        if route_matches(name, target):
            return name
    n = norm_route(target)
    for name in routes:
        if norm_route(name) == n:
            return name
    return None


# ------------------------------------------------------------------ 判定

@dataclass
class Finding:
    level: str
    code: str
    msg: str
    file: str
    line: int
    detail: str = ""


def analyze(files: list[FileInfo], max_depth: int) -> tuple[list[Finding], dict]:
    findings: list[Finding] = []
    screens: dict[str, Screen] = {}
    routes: dict[str, Route] = {}
    for fi in files:
        for s in fi.screens:
            screens.setdefault(s.name, s)
        for r in fi.routes:
            routes.setdefault(r.name, r)

    if not routes:
        return findings, {"routes": 0, "screens": len(screens), "nav_calls": 0}

    # route → 挂载的 Screen（lambda 体里第一个大写开头的调用）
    by_file = {fi.rel: fi for fi in files}
    for r in routes.values():
        fi = by_file[r.file]
        seg = fi.clean[r.start:r.end]
        # 优先找已登记的 Screen
        hit = None
        for m in RE_SCREEN_CALL.finditer(seg):
            cand = m.group(1)
            if cand in screens:
                hit = cand
                break
        if hit is None:
            m = RE_SCREEN_CALL.search(seg)
            if m:
                hit = m.group(1)
        r.screen = hit

    # ---------------------------------------------------------- IA-1
    # 同一屏被挂到多个路由 = 同一份内容出现在两个入口
    screen_routes: dict[str, list[Route]] = {}
    for r in routes.values():
        if r.screen:
            screen_routes.setdefault(r.screen, []).append(r)
    for sc, rs in sorted(screen_routes.items()):
        if len(rs) > 1:
            names = " / ".join(sorted(x.name for x in rs))
            findings.append(Finding(
                "ERROR", "IA-1",
                f"同一屏被挂到 {len(rs)} 个路由：{sc} ← {names}",
                rs[0].file, rs[0].line,
                "同一份界面出现在两个入口，用户会问「这两个有什么区别」。"
                "要么合并成一个入口，要么拆成两个真不同的界面。",
            ))

    # ---------------------------------------------------------- IA-2
    # 设置页里出现跳转入口。
    # 注意：跳转写在 Screen 的函数体里，不在 composable("settings"){ } 的 lambda 里——
    # 后者通常只有一句 SettingsScreen()。所以要点名「设置屏」再去扫它的体。
    settings_screens: set[str] = set()
    for r in routes.values():
        if SETTINGS_HINT.search(r.name) and r.screen:
            settings_screens.add(r.screen)
    for sc_name in screens:
        if SETTINGS_HINT.search(sc_name):
            settings_screens.add(sc_name)

    for sc_name in sorted(settings_screens):
        sc = screens[sc_name]
        fi = by_file[sc.file]
        seg = fi.clean[sc.start:sc.end]
        for m in RE_NAV.finditer(seg):
            tgt = (m.group(1) or m.group(2) or "").strip()
            if not tgt:
                continue
            if SETTINGS_OK.search(tgt) or SETTINGS_OK.search(norm_route(tgt)):
                continue
            findings.append(Finding(
                "WARN", "IA-2",
                f"设置页里出现跳转入口：navigate(\"{tgt}\")",
                sc.file, fi.idx.line_of(sc.start + m.start()),
                "设置页只放配置（开关/数值/账号/关于/危险操作）。"
                "「管理存储」「添加存储」这类属于功能入口，应放在对应功能的层级里。",
            ))

    # ---------------------------------------------------------- IA-3
    # 单击直接触发重操作
    for fi in files:
        for brace, end in click_bodies(fi):
            seg = fi.struct[brace:end]
            hm = RE_HEAVY.search(seg)
            if hm:
                findings.append(Finding(
                    "WARN", "IA-3",
                    f"单击回调里直接调用 {hm.group(1)}()——重操作不该由单击触发",
                    fi.rel, fi.idx.line_of(brace + hm.start()),
                    "单击 = 打开/选中。下载、删除、上传要走详情页按钮、多选后的操作条或长按菜单。",
                ))
                break  # 每个文件报一处即可，避免同一屏刷屏

    # ---------------------------------------------------------- 路由图
    # 收集**全局** navigate 调用，并记下它所在的最内层 Screen。
    # 为什么要全局扫：底部 tab 栏的入口写在 NavigationBar 里，
    # 而那个宿主函数通常不挂任何 route。只扫 route 的 lambda 会把整个
    # tab 栏当不存在，然后把所有 tab 页判成死路由。
    navs: list[tuple[str, "Screen | None"]] = []
    for fi in files:
        for m in RE_NAV.finditer(fi.clean):
            tgt = (m.group(1) or m.group(2) or "").strip()
            if not tgt:
                continue
            real = find_route(tgt, routes)
            if not real:
                continue
            ctx: Screen | None = None
            for sc in fi.screens:
                if sc.start < m.start() < sc.end:
                    if ctx is None or sc.start > ctx.start:
                        ctx = sc          # 取最内层
            navs.append((real, ctx))

    # route → route 的跳转图
    graph: dict[str, set[str]] = {r: set() for r in routes}

    # 建 route → route 的边：只有「挂在 route 上的屏」里的跳转才算下一层
    for tgt, ctx in navs:
        if ctx and ctx.name in screen_routes:
            for owner in screen_routes[ctx.name]:
                graph.setdefault(owner.name, set()).add(tgt)

    # ---------------------------------------------------------- IA-4
    # 死路由：全局没有任何 navigate 指向它、也不是起点
    starts: set[str] = set()
    for fi in files:
        for m in RE_START.finditer(fi.clean):
            t = (m.group(1) or m.group(2) or "").strip()
            if t:
                real = find_route(t, routes)
                if real:
                    starts.add(real)

    pointed = {t for t, _ in navs}
    for r in routes.values():
        if r.name in starts or r.name in pointed:
            continue
        findings.append(Finding(
            "WARN", "IA-4",
            f"死路由：\"{r.name}\" 定义了，但没有任何入口指向它",
            r.file, r.line,
            "要么补入口，要么删掉。重构后遗留的页面最常出现在这里。",
        ))

    # ---------------------------------------------------------- IA-5
    # 一级页 = startDestination + 「宿主不是 route 挂载」的跳转目标（tab 栏就在这类宿主里）
    roots = set(starts) | {t for t, ctx in navs if ctx is None or ctx.name not in screen_routes}
    if not roots:
        roots = {r for r in routes if r not in pointed}

    depth = {r: 0 for r in roots}
    queue = list(roots)
    while queue:
        cur = queue.pop(0)
        for nxt in graph.get(cur, ()):
            if nxt not in depth or depth[nxt] > depth[cur] + 1:
                depth[nxt] = depth[cur] + 1
                queue.append(nxt)
    for r, d in sorted(depth.items()):
        if d >= max_depth + 1:
            rt = routes[r]
            findings.append(Finding(
                "WARN", "IA-5",
                f"导航深度 {d} 层：\"{r}\" 要连点 {d} 次才到（约定上限 {max_depth}）",
                rt.file, rt.line,
                "tab 一级 → 详情二级，就到底了。再深用户会迷路，返回键也会变得难以预测。",
            ))

    return findings, {"routes": len(routes), "screens": len(screens),
                      "nav_calls": sum(len(f.nav_calls) for f in files)}


# ------------------------------------------------------------------ 输出

C_OK = "\033[32m"
C_ERR = "\033[31m"
C_WARN = "\033[33m"
C_DIM = "\033[2m"
C_B = "\033[1m"
C_0 = "\033[0m"


def main() -> int:
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("src", nargs="?", default="app/src/main/java")
    ap.add_argument("--max-depth", type=int, default=2)
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--no-color", action="store_true")
    args = ap.parse_args()

    root = Path(args.src).resolve()
    if not root.exists():
        print(f"ERROR: 目录不存在：{root}", file=sys.stderr)
        return 2

    files: list[FileInfo] = []
    for p in sorted(root.rglob("*.kt")):
        parts = set(p.parts)
        if parts & {"build", ".gradle", ".git", ".idea"}:
            continue
        if any(part.startswith(".") for part in p.relative_to(root).parts[:-1]):
            continue
        try:
            files.append(parse_file(p, root))
        except Exception as e:                      # 单文件解析失败不该让整轮挂掉
            print(f"WARN: 跳过 {p.name}：{e}", file=sys.stderr)

    findings, stats = analyze(files, args.max_depth)

    if args.json:
        print(json.dumps({"findings": [f.__dict__ for f in findings], **stats},
                         ensure_ascii=False, indent=2))
        return 1 if any(f.level == "ERROR" for f in findings) else 0

    col = (lambda c: "") if args.no_color else (lambda c: c)
    print()
    print(f"{col(C_B)}信息架构检查（lint-ia）{col(C_0)}")
    print("═" * 56)
    if stats["routes"] == 0:
        print(f"  {col(C_DIM)}没找到 NavHost / composable(route) 定义，跳过结构判定。{col(C_0)}")
        print(f"  扫描 {len(files)} 个 .kt 文件，识别 {stats['screens']} 个 @Composable 屏。")
        print()
        print("IA_SUMMARY errors=0 warns=0 routes=0 screens=%d" % stats["screens"])
        return 0
    print(f"  扫描 {len(files)} 个 .kt 文件 · 路由 {stats['routes']} 条 · "
          f"屏 {stats['screens']} 个 · navigate 调用 {stats['nav_calls']} 处")

    order = {"ERROR": 0, "WARN": 1}
    for f in sorted(findings, key=lambda x: (order.get(x.level, 9), x.code, x.file, x.line)):
        color = col(C_ERR) if f.level == "ERROR" else col(C_WARN)
        print()
        print(f"{col(C_B)}{color}{f.level}{col(C_0)}{col(C_B)} [{f.code}]{col(C_0)} {f.msg}")
        print(f"    {col(C_DIM)}{f.file}:{f.line}{col(C_0)}")
        if f.detail:
            print(f"    {col(C_DIM)}{f.detail}{col(C_0)}")

    errors = sum(1 for f in findings if f.level == "ERROR")
    warns = sum(1 for f in findings if f.level == "WARN")
    print()
    print("═" * 56)
    print(f"ERROR: {errors}    WARN: {warns}")
    if errors:
        print("结论：结构层面有硬伤。先合入口/拆界面，再谈视觉。")
    elif warns:
        print("结论：能跑，但信息架构有可疑处。逐条看一眼，能解释就过。")
    else:
        print("结论：结构干净。")

    print(f"IA_SUMMARY errors={errors} warns={warns} routes={stats['routes']} "
          f"screens={stats['screens']}")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
