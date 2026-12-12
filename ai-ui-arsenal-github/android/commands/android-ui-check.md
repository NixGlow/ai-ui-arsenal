---
description: Android UI 交付前自检：跑 lint、渲染、看图、度量、编译，按风格层逐条核对
argument-hint: [可选：模块名或屏幕名，留空则全项目]
---

对 `$ARGUMENTS`（留空则全项目）做一次 Android UI 交付自检。

## 0. 产品与入口（先查这个，再查代码）

这一步一半能自动判。先跑机器，再补人判：

```bash
./scripts/lint-ia.sh app/src/main/java
```

| 命中 | 含义 | 优先级 |
|---|---|---|
| `IA-1` | 同一屏被挂到两个路由——页面重复 | **P0** |
| `IA-2` | 设置页里出现跳转入口——嵌套入口 | **P0** |
| `IA-3` | 单击直接触发下载/删除——点击语义越界 | **P0** |
| `IA-4` | 死路由——重构遗留的页面 | P1 |
| `IA-5` | 导航深度 ≥3 层——层级过深 | P1 |

机器查不了、必须人判的（对照 `CLAUDE.md` §0.2 三张表）：

```
□ 有没有不在功能清单里的功能？（最近访问 / 推荐 / 统计 / 引导）
□ 不可逆操作（删除 / 覆盖 / 移动）有没有二次确认或撤销？
□ 每个空态有没有出口？加载态、错误态能不能重试？
```

**只要 P0 命中，先改结构再谈视觉。** 这不是配色能救的问题。

## 1. 机械检查（写法）

```bash
./scripts/lint-ia.sh app/src/main/java     # 结构：入口 / 层级 / 路由
./scripts/lint-ui.sh app/src/main/java     # 写法：API / Token / 动效
```

- ERROR 必须降到 0，逐条修完再继续。
- WARN 逐条判断：确属合理例外，在该行尾加 `// lint-ignore: <理由>`，**必须写理由**。

## 2. 编译

```bash
./gradlew :app:assembleDebug
```

编译不过就不要往下走，也不要贴整段 stacktrace——只取最里层 `Caused by` 那一行。

## 3. 判定风格层

```bash
# 有没有用 Miuix？
grep -rn "top\.yukonga\.miuix" app/src/main/java | head -2
# 有没有用 Expressive 专有能力？
grep -rn "MotionScheme\|MaterialShapes\|segmentedShapes" app/src/main/java | head -2
# 有没有混进手写曲线（MD3 写法混进 M3E 项目 = 混搭）
grep -rn "tween(\|FastOutSlowInEasing" app/src/main/java | head -2
```

判定：

| 命中情况 | 结论 |
|---|---|
| 有 `top.yukonga.miuix`，无 `MaterialTheme` | Miuix 项目，正常 |
| 有 `MotionScheme` / `MaterialShapes`，无 `tween(` | M3E 项目，正常 |
| 两者都命中 | **混搭**，停下来报告冲突文件（大概率是两层动效/主题），不要自作主张删代码 |
| 只有 `tween(` | MD3 项目，正常 |

> ⚠️ 不要用 `MaterialExpressiveTheme` 来判定——material3 里没有这个函数，grep 永远不会命中。

## 4. 视觉检查（渲染结果）

**这一段不能跳。** lint 只查写法，这里查的是"画出来对不对"。

```bash
./scripts/ui-render.sh                    # 渲染 → build/ui-shots/*.png
./scripts/ui-gate.sh build/ui-shots       # 度量门禁，退出码必须 0
```

至少六张：竖屏浅色 / 竖屏深色 / 横屏 / 空 / 加载 / 错误（与 `/ui-screen` 的验收口径一致）。

**然后用 Read 工具把 PNG 逐张看一遍。**
度量给的是异常点（「焦点比 1.05」），图片给的是「为什么难受」。
只跑脚本不看图 = 把 measure.py 当成又一个 lint。

按 `android-ui-visual` 的 P0/P1/P2 分级处理。

## 5. 运行时（前五项一项都不查「能不能用」）

加载 `runtime-verify`。没有真机/模拟器就写「未验证」，**不要默认通过**。

```bash
adb shell am force-stop <pkg>
adb shell am start -n <pkg>/.MainActivity
adb logcat -c && adb logcat | grep -iE "FATAL|AndroidRuntime" | head
```

```
□ 冷启动白屏 ≤ 800ms，首屏 1.5s 内有内容或骨架
□ 每个 tab 都能打开，切换 ≤ 300ms，不闪白
□ 每个二级页进出正常，返回后滚动位置还在
□ 返回键逐级退，不会一次退出
□ 杀进程重进，存储源/登录态还在
□ 所有可点元素：点击后 150ms 内有可见变化
□ 刷新：有 loading（≥300ms），完成后有痕迹；不是"点了没反应"
□ 空 / 错 / 无权限：三态都能真的触发，且都有出口
□ 错误文案是人话，原始 code/stacktrace 在折叠区里
□ 动态取色：换壁纸后至少 4 处变色，ΔHue ≥ 30°
```

有本地 HTTP 服务的，额外：

```bash
bash scripts/smoke.sh --base http://<局域网IP>:<端口>
```

```
□ 端口在听（不是只绑 127.0.0.1）
□ 每个端点 GET 不是 405/404
□ 用系统浏览器打开一次（不是 App 内 WebView）
```

## 6. 动效与导航（录屏，不是截图）

```bash
adb shell screenrecord --time-limit 10 /sdcard/ui.mp4 && adb pull /sdcard/ui.mp4 .
```

```
□ tab 切换是 fade through，不是整页横推
□ 进详情 / 返回：同一段动画正放与倒放，不闪回
□ 转场期间没有白闪/黑闪（每帧都是主题色）
□ 导航隐藏/显示时，列表底部没有突然多出/少掉一块
□ 滚动时导航不抖（不会因 1px 滚动反复隐藏）
□ 多选条出现时导航栏隐藏（不是两层叠着）
```

## 7. 视觉方向一致性

```bash
ls DESIGN.md reference/ 2>/dev/null
```

- 没有 `DESIGN.md` → 加载 `android-design-direction` 生成一份，先让用户确认
- 有 → 抽查本次改动的界面：色板取自第 2 节？字体取自第 3 节？
  焦点载体取自第 5 节？有没有体现第 6 节的签名元素？

## 8. 输出

```
## 结论
<可以交付 / 有 N 个阻塞问题>

## 阻塞（P0）
- 产品: 设置页有「管理存储」，与文件页重复 — 删除入口，保留切换器
- 文件:行号 — 问题 — 修法
- 运行时: POST /api/mounts 405 — 路由只注册了 GET

## 建议（P1）
- ...

## 已核对（指不出产物的一律挪到"未验证"）
- 产品：三张表已对，无凭空功能 / 无重复入口
- lint-ia ERROR 0 → `.ui-evidence/lint-ia-*.json`
- lint ERROR 0 → `.ui-evidence/lint-ui-*.json`
- ui-gate 退出码 0 → `.ui-evidence/ui-gate-*.json`
- smoke 通过 → `.ui-evidence/smoke-*.json`
- 截图 N 张已看 → `build/ui-shots/` 里真有 N 个 PNG
- 编译通过 → 贴 `BUILD SUCCESSFUL` 那两行
- 运行时：冷启动 1.2s / 4 tab / 6 二级页 / 刷新有 loading
- 端点：5 个 GET 全 2xx，浏览器直开正常
- 转场：录屏已看，无闪白

## 未验证
- 动态取色（手边没有第二张壁纸）
```

不要写"整体良好""可以进一步优化"这类没有信息量的话。
**没检查的项就写"未检查"，不要默认通过。**
