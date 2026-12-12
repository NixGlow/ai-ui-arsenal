---
name: runtime-verify
description: 交付前把应用真的跑起来验一遍：冷启动、每个 tab、每个二级页、本地 HTTP 服务每个端点、四态与反馈、动态取色对比、录屏看转场。编译通过和截图通过都不等于能用。被说"连不上 / 点了没反应 / 打开是 Method Not Allowed / 取色没变化"时使用。
metadata:
  stage: 验收（在渲染门禁之后）
---


## 读取预算（别超 ≈3k tokens）

| 要什么 | 读哪 |
|---|---|
| 验收流程与判据 | 本文 |
| 自动跑 HTTP 冒烟 | `scripts/smoke.sh` |
| 静态看图形 | `android-ui-visual` |

> **这一层不产生新界面，只产生一张「能用/不能用」的判定表。**
> 它比视觉门禁更重要：视觉 80 分的应用能用，视觉 95 分但连不上的应用是零分。

# 跑起来才算完成

## 0. 三个「不算完成」

| 你以为完成了 | 实际 |
|---|---|
| `assembleDebug` 通过 | 只证明语法和依赖对，不证明能启动、不证明首屏有数据 |
| 六张截图都好看 | 只证明 6 个静态状态好看，不证明点击有反应、不证明转场不闪 |
| 接口代码写完了 | 只证明函数存在，不证明路由注册了、不证明返回 200 |

**没跑过的功能，在回复里写「未验证」，不要写「已完成」。**

## 1. 启动链路（5 分钟，必须每项都点）

```
① 冷启动（adb shell am force-stop <pkg> 再启动）
   → 白屏 ≤ 800ms；首屏 1.5s 内出现内容或骨架
② 每个 tab 点一遍
   → 每个 tab 首屏都有内容；切换 ≤ 300ms；不闪白
③ 每个二级页进出一次
   → 能进、能返回、返回后列表滚动位置还在
④ 返回键逐级退
   → 不会一次退出 App，不会退到空白页
⑤ 杀进程重进
   → 登录态/存储源还在；不会回到引导页
⑥ 旋转一次 / 分屏一次
   → 不重建丢状态、不崩
```

命令：

```bash
adb shell am force-stop <pkg>
adb shell am start -n <pkg>/.MainActivity
adb logcat -c && adb logcat | grep -iE "FATAL|AndroidRuntime|E/" | head -20
```

**任何一项失败 → 停止验收，先修这个。** 后面所有视觉项都建立在「能跑」之上。

## 2. 本地服务 / HTTP 端点

自建 HTTP 服务（WebDAV、本地 API、投屏、调试端口）是最容易「写完就算完」的部分。

### 必测五项

```bash
BASE=http://127.0.0.1:5244

# ① 端口是否在听
curl -sS -o /dev/null -w '%{http_code}\n' "$BASE/" --max-time 3

# ② 每个端点 GET 一遍 —— 405 就是失败
for p in / /dav /api/list /api/mounts /health; do
  printf '%-14s %s\n' "$p" "$(curl -sS -o /dev/null -w '%{http_code}' "$BASE$p" --max-time 3)"
done

# ③ POST 端点用最小 body 打一次
curl -sS -i -X POST "$BASE/api/mounts" -H 'Content-Type: application/json' -d '{}' --max-time 3 | head -5

# ④ 局域网 IP（不是 127.0.0.1）—— 换台设备/浏览器访问
curl -sS -o /dev/null -w '%{http_code}\n' "http://<局域网IP>:5244/" --max-time 3

# ⑤ 浏览器直开一次（用 Chrome，不是 App 内 WebView）
```

### 判读

| 现象 | 病因 | 修法 |
|---|---|---|
| `405 Method Not Allowed` | 路径注册了，**方法没注册**（只挂了 GET，浏览器发的是别的） | 检查路由表：`route("/x") { get {} }` 缺 `post`/`options`；WebDAV 要有 `PROPFIND` |
| `404` | 路径前缀不一致（`/dav` vs `/dav/`） | 统一末尾斜杠；注册时都加 `{...}` 通配 |
| 连接被拒 | 只绑了 `127.0.0.1`，没绑 `0.0.0.0` | 绑定改 `0.0.0.0`；Android 还要 `usesCleartextTraffic` |
| 浏览器打开是下载/空白 | `Content-Type` 错 / 返回了文件流 | HTML 入口必须 `text/html` |
| 手机能开、电脑不能 | 防火墙 / 不同网段 / AP 隔离 | 提示用户；并在 UI 上显示实际监听地址 |

> ⚠️ **不要只在 App 内 WebView 里测。** WebView 会带 cookie、走内部拦截，把 405 掩盖成正常页面。
> 必须用系统浏览器 + 局域网 IP 测一次。

一键跑：`bash scripts/smoke.sh --base http://127.0.0.1:5244`

## 3. 四态与反馈（逐动作填表）

每个会发请求/读磁盘的动作，填一行：

| 动作 | idle | loading | success | error | 反馈位置 |
|---|---|---|---|---|---|
| 刷新列表 | 列表 | 顶部进度条 + 骨架 | 列表更新 + 「刚刚更新」 | inline 条 + 重试 | 顶部 |
| 切换存储源 | 当前源 | 骨架 | 新源根目录 | 保留旧源 + toast | 顶部 |
| 下载文件 | — | 传输 tab 角标 + 进度 | 「已完成」通知 | 失败项 + 重试 | 通知/传输页 |
| 删除 | — | 按钮 loading | 列表移除 + 撤销 5s | toast | 底部 |
| 打开文件夹 | — | 200ms 内进转场 | 列表 | 面包屑回退 + inline 错误 | 页内 |

### 三条硬判据

1. **刷新必须有可见响应。** 用户点刷新后 150ms 内要看到「在转」；
   即使数据 50ms 就回来了，也要保证 loading 至少显示 **300ms**——否则用户看到的是「什么都没发生」。
2. **按钮点击必须有按压态**，且请求期间禁用（防重复提交）。
3. **错误必须人话。** 见下。

### 错误文案三层

```
标题（人话）：无法读取这个文件夹
正文（原因 + 动作）：系统限制了 Android/data 的访问。请到「设置 → 应用 → 所有文件访问权限」授权后重试。
按钮：[去授权] [重试]
折叠：▸ 技术详情
      code=500 failed get objs: open /storage/emulated/0/Android/obb: permission denied
```

**禁止**把 `code=500 failed get objs: ...` 直接铺在页面上当主文案。
原始错误只能出现在折叠区，且默认收起。

**禁止**整页红底。红色是危险色，不是错误色。读取失败用 inline 条 + `errorContainer` 淡背景。

## 4. 动态取色验收

「开了跟没开一样」是最常见的假实现。原因是只把 `primary` 接了动态色，
而页面 90% 面积用的是写死的 `surface` / `background`。

### 验收方法（必须做，不能靠感觉）

```
① 关闭动态取色 → 截屏 A
② 换一张主色完全不同的壁纸（红 → 蓝）→ 开启动态取色 → 截屏 B
③ 并排看：primary / secondary / surfaceContainer / 按钮 / 选中态 至少 4 处变色
④ 用取色器量 primary 的色相：ΔHue ≥ 30° 才算「看得出来」
```

### 常见假实现

| 症状 | 原因 |
|---|---|
| 只有开关那一行变色 | 主题只包了设置页，没包整个 `Scaffold` |
| 只有按钮变色，背景还是灰白 | `surface` / `background` 写死成 `Color(0xFFF...)` |
| 变色了但很脏 | 直接把 `primary` 当大面积背景；动态色只适合做强调，不适合铺底 |
| 深色模式下没变化 | 只接了 light scheme，`darkColorScheme` 没走 `dynamicDarkColorScheme` |

> 设计上：动态取色开启时，人格层色板本就不生效（见 `CLAUDE.md` §1b）。
> 这是预期行为，但**必须在开关的副标题里写清楚**，否则用户以为是 bug。

## 5. 动效验收（录屏，不是截图）

```bash
adb shell screenrecord --time-limit 10 /sdcard/ui.mp4
adb pull /sdcard/ui.mp4 .
# 0.25× 播放，或抽帧：ffmpeg -i ui.mp4 -vf fps=8 frames/f_%03d.png
```

逐项看：

```
□ tab 切换：是淡入淡出，不是整页横推
□ 进详情：内容从右侧微移进，标题不跳
□ 返回：反向播放同一段，不是闪回
□ 转场中每一帧背景都是主题色（没有白闪/黑闪）
□ 底部导航隐藏/显示时，列表底部没有突然多出/少掉一块空白
□ 列表滚动时导航栏不抖（不会因为 1px 滚动反复隐藏显示）
□ 图片加载完成后，标题不被挤下去（预留了固定高度）
```

**转场是最容易「代码看起来对、实际很难看」的部分。** 静态截图完全看不出来。

## 6. 输出格式

```
### 运行时验收
| 项 | 结果 | 现象 |
|---|---|---|
| 冷启动 | 通过 / 失败 | 首屏 1.2s |
| 每个 tab | 3/3 | — |
| 二级页进出 | 5/5 | 文件详情返回后滚动位置丢失 |
| HTTP 端点 | 4/5 | POST /api/mounts → 405 |
| 四态 | 12/14 | 刷新无 loading、删除无撤销 |
| 动态取色 | 失败 | 只有按钮变色，背景写死 |
| 转场录屏 | 未验证 | — |

### 阻塞
- POST /api/mounts 405 —— 路由只注册了 GET
- 刷新无任何可见响应 —— 缺 loading 态
```

**没跑的项写「未验证」，不要默认通过。**
