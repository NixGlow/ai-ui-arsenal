---
name: compose-ui
description: 编写或修改 Android Jetpack Compose 界面时先加载的工程底线：Scaffold 与 insets、状态提升、Lazy 列表、崩溃排查、自适应、无障碍、验收流程，并据此判断该用 m3e-ui、md3-ui 还是 miuix-ui。只管别写错，不管长什么样。
metadata:
  stack: Kotlin 2.3.x（Paparazzi 链路必须是 2.3.x）/ Compose BOM 2026.11.01 / minSdk 26+
---


## 读取预算（别超 ≈3k tokens）

| 要什么 | 读哪 |
|---|---|
| 工程底线（insets / 状态提升 / Lazy / 崩溃） | 本文 |
| 状态矩阵 / 无障碍 / 性能 / 平台 / 内容 | `references/quality-gates.md`（~2k，按需） |
| M3E 人格层字段名 | `designsystem/personality-api.md`（~1.2k，按需；MD3 用 `Md3Tokens.kt`，Miuix 用 `MiuixTokens.kt`） |

> ⚠️ 这一层管的是「别写错」，**不涉及视觉参考图**——
> 写界面时不需要读 `android-design-direction/references/` 下的任何图。

# Compose 工程底线

> 这个文件管两件事：**别写崩**、**别乱堆**。
> 视觉规范不在这里，选完风格层后去看对应文件。

## 0. 先问产品，再问 API

**API 决定"能用哪套"，产品类型决定"用多少表现力"。** 两者分开，别让 `MotionScheme` 的存在替你决定风格。

| 产品类型 | 默认人格 | 表现力预算 | 动效 |
|---|---|---|---|
| 工具 / 后台 / 数据密集 | Tool | 克制 | 只留按压（A）+ 页面转场（C），不做夸张形变 |
| 消费 / 内容 / 社交 | Classic | 完整 | A~E 都可用，一屏一个签名动效 |
| 品牌 / 营销 / 落地页 | 自定义色板 | 高 | 一个主视觉 + 一个记忆点，别每块都动 |
| 系统 / 设置 / 金融 | 平台原生 | 最低 | 几乎无装饰动效，优先可预期 |

回答不了"这是什么产品"时，先问用户；**不要默认上 Expressive**。
选了克制档也不代表要降 material3 版本——API 照用，只是不堆形变和回弹。

**克制 ≠ 空。** 密度按任务定：设置页低、列表/搜索中高、仪表盘高。
删的是无关装饰，不是上下文；"为了干净"藏掉有用信息，是最常见的降质。

## 0.1 开工前 30 秒

```bash
# 1. 项目用的是哪套主题？
#    注意：material3 没有 MaterialExpressiveTheme，判定只能靠真实存在的 API
grep -rn "MotionScheme\|MaterialShapes\|segmentedShapes" app/src/main/java | head -3
grep -rn "top\.yukonga\.miuix" app/src/main/java | head -3
# 2. material3 什么版本？
grep -rn "material3" gradle/libs.versions.toml app/build.gradle.kts | head -5
# 3. 有没有现成的 Token / 设计系统？
find . -path ./build -prune -o -name "*Token*.kt" -print
```

| 判断结果 | 加载 |
|---|---|
| `top.yukonga.miuix` 存在 | `miuix-ui` |
| `MotionScheme` / `MaterialShapes` / `segmentedShapes` 存在 | `m3e-ui` |
| 只有 `MaterialTheme`，material3 1.2–1.4 | `md3-ui` |
| 三者都搜不到 | **停下来问用户**，不要自己选 |

**一个项目只能有一个风格层。** 三套里任意两套混用都不是"混搭风"，是两层主题 + 两套弹层宿主，修起来比重写贵。

## 1. 骨架

```kotlin
Scaffold(
    topBar = { ... },
    bottomBar = { ... },                 // 与 NavigationBar 二选一
    contentWindowInsets = WindowInsets.safeDrawing,
) { inner ->
    LazyColumn(
        contentPadding = PaddingValues(
            start = 16.dp, end = 16.dp,
            top = inner.calculateTopPadding(),
            bottom = inner.calculateBottomPadding(),
        ),
    ) { ... }
}
```

- `enableEdgeToEdge()` 必须在 `onCreate` 调（Android 15+ 强制）。
- 可滚动内容必须吃掉 `inner` 的 padding，否则内容钻到状态栏下面。
- 有滚动收缩的 `TopAppBar` 时，`contentPadding.top` **不要**再 `+ sectionGap`——AppBar 折叠后那块空白不会消失。
- `safeDrawing` 只在最外层用。内层再叠 `.systemBarsPadding()` = 双倍留白。

## 2. 状态

**每屏先把状态列出来，再写 Content。** 只写 Content = 没做完：

| 状态 | 必须有？ | 底线 |
|---|---|---|
| Content | 是 | — |
| Loading | 是 | 骨架屏，不用居中转圈 |
| Empty | 是 | 图标 + 主文案 + 副文案 + 出口 |
| Error | 是 | 说人话的原因 + 重试 |
| Offline | 有网络就要 | 保留已有内容，别白屏 |
| Partial | 分页/多数据源 | 局部失败不拖垮整屏 |
| Permission | 有权限就要 | 解释用途 + 去设置 |
| Disabled | 有前置条件 | 说明为什么不可用 |

逐项验收见 `references/quality-gates.md` §1。状态没列全，不要开始写布局。

- 页面状态放 ViewModel，Composable 只做展示 + 回调。
- `remember` 只放纯 UI 瞬时状态（展开、聚焦、动画进度）。
- 跨配置变化要保留的用 `rememberSaveable`。
- Flow 一律 `collectAsStateWithLifecycle()`。
- 一次性事件（导航、Toast）用 `Channel` + `LaunchedEffect`，不要塞进 UiState 再 `LaunchedEffect(state.event)` 消费两次。

```kotlin
// ❌ 每次重组都新建 List，下游全部重组
val rows = items.map { it.toRow() }

// ✅
val rows = remember(items) { items.map { it.toRow() } }
```

## 3. 五个会崩的写法

这几条是 Compose 里最常见的运行时崩溃，AI 每个都会犯：

| 写法 | 崩法 | 改法 |
|---|---|---|
| `LazyColumn` 套在 `Column` 里 | `Vertically scrollable component was measured with an infinity maximum height` | 外层也是 `LazyColumn`，用 `item { }` 展开 |
| `LazyColumn` 套 `LazyColumn`（同方向） | 同上 | 内层改 `Column` + `forEach`，或合并成一个 Lazy |
| `height(IntrinsicSize.Min)` 里有 Lazy | 无限测量 | 换固定高度或 `SubcomposeLayout` |
| 在滚动容器里 `fillMaxSize()` | 高度被撑成无穷 | 改 `fillMaxWidth()` |
| `remember` 写在 `LazyColumn` 的 `item` 外却依赖 item 数据 | 数据变了 UI 不变 | 移进 `item` 内，或用 `key(item.id)` |

## 4. 列表

```kotlin
items(items, key = { it.id }, contentType = { it.type }) { item -> ... }
```

- **必须给 `key`**：不给的话增删会错位、丢滚动位置、丢输入框焦点。
- 异构列表给 `contentType`，否则复用池混乱、滚动掉帧。
- 不要在外层 `Modifier.animateItem()` 和手动 `animateContentSize()` 同时用。

## 5. 间距

- 全项目只用**一套刻度**（4/8/12/16/24/32/48 之类），不要这屏 12、那屏 18。
- 用 `Arrangement.spacedBy()` 或 `contentPadding` 统一给。**不要每个元素自己 `padding(vertical = 12.dp)`**——上下留白会叠加，你以为 12 实际是 24。
- 具体用哪几档，由风格层的 Token 决定（M3E 看 `M3E.Spacing`，MD3 看 `Md3.Spacing`，Miuix 看 `MiuixTokens.Spacing`）。

## 6. 组件选型

先问"官方有没有现成组件"，有就用。自己拼 `Row + Icon + Text` 冒充 `ListItem` 是最高频的降质行为。

| 场景 | 用 | 不要 |
|---|---|---|
| 页面顶栏 | `TopAppBar` / `MediumTopAppBar` | 自绘 Row |
| 底部主导航 | `NavigationBar` | `BottomAppBar` |
| 列表项 | `ListItem` | Row + Divider |
| 加载 | 骨架屏 / `LinearProgressIndicator` | 居中转圈 |
| 空状态 | 图标 + 主文案 + 副文案 + 出口按钮 | 一行灰字 |
| 开关 | `Switch` | Checkbox 冒充 |
| 筛选 | `FilterChip` | 带边框的 Button |

## 7. 性能

- 不在 composition 里做排序、格式化、正则 → `remember(key)` 或 ViewModel。
- 数据类尽量 `@Immutable`；`List` 用 `kotlinx.collections.immutable`，否则 Compose 认为它每帧都变。
- lambda 参数不要捕获不稳定的外部变量（每次重组新建对象 → 子组件全部重组）。
- `Modifier` 顺序：`size → clip → background → padding → clickable`。`padding` 在 `background` 前，背景就不含 padding 区。
- 图片用 Coil 并传 `size()`，不要 `fillMaxSize` 解原图。
- 可执行的验收见 `references/quality-gates.md` §3（release 构建、滚动、启动）。

## 8. 无障碍

- 图标按钮必须有 `contentDescription`；纯装饰传 `null`。
- 触控区 ≥ 48.dp。
- 字号用 `sp`，字体放大 1.3× 测一遍关键文本。
- 一行可点区域用 `Modifier.semantics(mergeDescendants = true)`，避免读屏念三遍。
- 完整清单见 `references/quality-gates.md` §2；`lint-ui.sh` 会抓空 `contentDescription` 和整文件缺语义。
- 字体放大 1.3× 只是底线，2.0× 不能截断关键操作。

## 9. 自适应

- 用 `currentWindowAdaptiveInfo().windowSizeClass` 判断 compact / medium / expanded，不要用 `screenWidthDp` 硬算。
- compact 单列；medium 双栏；expanded 用 `ListDetailPaneScaffold` / `SupportingPaneScaffold`。
- Feed 用 `LazyVerticalGrid(columns = GridCells.Adaptive(minSize = 280.dp))`，不要写死列数。
- 平板上正文 `widthIn(max = 840.dp)`；表单 640dp；设置页 720dp。不要让一行字横跨整屏。
- 表单加 `imePadding()`；根布局只加一次 `safeDrawing`，内层不要再叠 `systemBarsPadding()`。
- 折叠屏避开铰链；分屏/自由窗口拖到 500 / 700 / 900dp 各看一次。
- 横屏单独看一眼，不要只测竖屏。
- MD3 项目的断点、面板代码和验收清单见 `md3-ui` 的 `layout-recipes.md`。

## 10. 验收

```bash
./scripts/lint-ui.sh app/src/main/java        # ERROR 必须为 0
./gradlew :app:assembleDebug
adb exec-out screencap -p > shot.png
```

逐条回答，不许跳：

1. lint ERROR = 0？
2. `enableEdgeToEdge` 调了？内容有没有被状态栏压住？
3. 列表有 `key` 吗？有没有踩第 3 节那五个崩溃写法？
4. 自检：暗色模式、横屏、字体 1.3× / 2.0× 各跑过一遍？
5. 有没有自绘官方已有的组件？
6. 状态矩阵齐不齐？空 / 加载 / 错误三张截图看过吗？
7. TalkBack 走一遍主路径，焦点顺序对不对？
8. 列表 / 搜索结果有没有给够上下文（片段、面包屑、关键字段）？
9. 返回手势、旋转、深链各试一次？
