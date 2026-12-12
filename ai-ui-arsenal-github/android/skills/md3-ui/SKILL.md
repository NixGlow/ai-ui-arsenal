---
name: md3-ui
description: 项目用经典 Material Design 3（material3 1.2–1.4）时加载。约束色彩角色、字阶、形状、色调高程与组件选型，禁止混入 Expressive 专有组件。新建/改造 M3 界面、统一主题、修"配色乱/层级糊"时使用。
metadata:
  stack: Compose BOM 2024.x–2026.x / material3 1.2–1.4 / 不依赖 Expressive API
---


## 读取预算（别超 ≈4k tokens）

| 要什么 | 读哪 | 大概多大 |
|---|---|---|
| M3 怎么写 | 本文 | 本文 |
| 抄一屏 | `references/golden-screen.kt` | ~2k |
| 6 步构图 | `references/composition-recipe.md` | ~2k |
| 断点 / 双栏 / 平板 / 折叠屏 | `references/layout-recipes.md` | ~2k |
| 主题 / 动态色 / 字阶 / 形状 / 动效 | `references/theme-recipe.md` | ~2k |
| 反模式 | `references/anti-slop.md` | ~1.5k |
| 尺寸 / 语义色 token | `designsystem/Md3Tokens.kt`（`--style md3` 会装） | ~0.6k |

> ℹ️ MD3 **没有** `Personality` / `AppTheme` 那套人格层（那是 M3E 专用）。
> 主题入口就是项目自己的 `MaterialTheme`；success / warning 用 `md3SemanticColors()`。
> ⚠️ 能自动判的规则跑 `lint-ui.sh` / `ui-gate.sh` 就有结论。
> ℹ️ `m3e-ui/references/golden-screen.kt` 是 **M3E** 样板，用 Expressive 专有组件——
> 经典 M3 项目不要抄它；抄 `md3-ui/references/golden-screen.kt`。

# Material Design 3（经典）规范

> 本文件只管"长什么样"。Scaffold、insets、Lazy 列表、状态提升、崩溃排查在 `compose-ui` 里，
> 两者配合使用：先过工程底线，再套本文件的视觉规则。

> MD3 的"高级感"不来自配色，来自**角色分配严格 + 层级只靠色调 + 一屏一个焦点**。
> 你会本能地想加阴影、加渐变、加彩色——这三件事在 MD3 里都是降质操作。

## 0. 先确认你不是在写 M3E

| 你可能想写 | 属于 | MD3 里怎么办 |
|---|---|---|
| `MotionScheme` / `MaterialShapes` | M3E | `RoundedCornerShape` + `animateFloatAsState` |
| `MotionScheme.expressive()` | M3E | 用 `tween(300, FastOutSlowInEasing)` 或 M3 motion tokens |
| `SplitButton` / `ButtonGroup` / `FloatingToolbar` | M3E | `Button` + `OutlinedButton`；底部用 `NavigationBar` |
| `MaterialShapes` / `Morph` | M3E | `RoundedCornerShape` + `animateFloatAsState` |
| `WavyLinearProgressIndicator` | M3E | `LinearProgressIndicator` |
| `expressiveLightColorScheme()` | M3E | `lightColorScheme()` |

用错会直接编译失败，别凭记忆写——不确定就在 Android Studio 里补全确认。
详见 `references/md3-vs-m3e.md`。

## 1. 色彩：只允许角色，不允许色值

Compose 的 `ColorScheme` 有 29 个颜色角色，业务代码只能用角色名。组件里出现 `Color(0xFF...)` 一律不合格。

### 最重要的一条：surface 有五层

```
surfaceContainerLowest   ← 最底层（页面背景）
surfaceContainerLow
surfaceContainer         ← 默认卡片
surfaceContainerHigh
surfaceContainerHighest  ← 最上层（悬浮/选中）
```

**层级靠这五层区分，不靠阴影、不靠透明度。** 卡片叠卡片时，内层必须比外层高一级，否则看不出层次。

### 角色用途（写之前对一遍）

| 角色 | 用在哪 | 常见误用 |
|---|---|---|
| `primary` | 唯一主操作、选中态、进度 | 当标题颜色用（会变成满屏蓝） |
| `primaryContainer` | 选中项背景、强调卡片 | 和 `primary` 混用 |
| `surface` / `surfaceContainer*` | 背景与容器 | 用 `Color.White` / `Color.Black` |
| `onSurface` | 主要文字 | — |
| `onSurfaceVariant` | 次要文字、图标 | 用 `onSurface` 加小字号（看着像没排好） |
| `outline` | 输入框边框 | 用在分隔线上（该用 `outlineVariant`） |
| `outlineVariant` | 分隔线、弱边框 | 用在可获得焦点的元素上（对比度不足） |
| `error` | 错误、破坏性操作 | 当"警示黄"用（MD3 没有 warning 角色） |
| `tertiary` | 与主色形成对比的强调 | 当第二主色到处用 |

需要 success / warning 这类语义色时，在 `Md3Tokens.kt` 的 `md3SemanticColors()` 里基于 `colorScheme` 派生，**不要散落十六进制**。

### 深色模式

- 用 `darkColorScheme()`，或 Android 12+ 用 `dynamicDarkColorScheme(context)`。
- 深色下不要直接反色：容器层级仍要保留（`surfaceContainerLowest` 在深色里是最暗，不是最亮）。
- 深色下阴影几乎不可见，层级必须靠 `surfaceContainer*` 和 `outlineVariant`。

## 2. 字阶：15 档，只用语义

| 类别 | 档位 | 用途 |
|---|---|---|
| display | large / medium / small | 单个大数字、Hero 标题（一屏最多一处） |
| headline | large / medium / small | 页面级标题 |
| title | large / medium / small | 区块标题、卡片标题、AppBar 标题 |
| body | large / medium / small | 正文 |
| label | large / medium / small | 按钮、标签、导航文字 |

- 禁止 `fontSize = 18.sp`。中间值不存在，需要更弱就降一档 + 换 `onSurfaceVariant`。
- 强调用**字重 + 颜色**，不是放大字号。
- 正文行高 ≥ 1.5×（`bodyLarge` 自带 24sp/16sp）。

## 3. 形状：5 档，不要自创

`extraSmall(4) / small(8) / medium(12) / large(16) / extraLarge(28)`

| 元素 | 形状 |
|---|---|
| Chip、小标签 | `small` |
| 按钮、输入框 | `extraSmall` ~ `small` |
| 卡片 | `medium` ~ `large` |
| 底部弹层、对话框 | `extraLarge`（顶部两角） |
| 头像、FAB | `CircleShape` |

一个屏幕里超过 3 种圆角半径 = 视觉噪声。全部走 `MaterialTheme.shapes.*`。

## 4. 高程：色调，不是阴影

```kotlin
// ✅
Surface(tonalElevation = 3.dp, shape = MaterialTheme.shapes.medium) { ... }

// ❌
Card(modifier = Modifier.shadow(8.dp))
```

`Modifier.shadow` 只允许用于"临时浮层"：FAB、BottomSheet 展开态、DropdownMenu。

## 5. 组件选型表

| 场景 | 用 | 不要 |
|---|---|---|
| 主操作 | `Button`（filled） | 三个同权重按钮并排 |
| 次要操作 | `OutlinedButton` / `TextButton` | 给 filled 按钮调淡色冒充次级 |
| 卡片 | `Card` / `ElevatedCard` / `OutlinedCard` | 自绘 Box + background |
| 列表 | `ListItem` | Row + Divider |
| 顶部导航 | `CenterAlignedTopAppBar`（仅一级页）/ `TopAppBar` | 自绘 + chevron |
| 底部导航 | `NavigationBar` + `NavigationBarItem` | BottomAppBar |
| 弹窗 | `AlertDialog` / `BasicAlertDialog` | 自绘 Dialog |
| 选择 | `FilterChip`（多选）/ `SegmentedButton` | 一排 Switch |
| 加载 | `LinearProgressIndicator` / 骨架屏 | 居中 `CircularProgressIndicator` 撑满全屏 |
| 空状态 | 图标 + `titleMedium` + `bodyMedium` + 按钮 | 一行灰字 |

**一屏最多一个 filled Button。** 这是最容易破的规则。

> `SearchBar` / `DatePicker` / `TimePicker` / `PullToRefresh` / `Carousel` 的可用性随 material3 版本变化。
> 用之前先看 `libs.versions.toml`；不确定就查 IDE 补全，不要凭记忆写。

## 6. 动效

MD3 用时长 + 曲线，不用弹簧：

```kotlin
// 进入 / 强调
tween(durationMillis = 300, easing = FastOutSlowInEasing)
// 小元件反馈
tween(durationMillis = 150)
// 离场
tween(durationMillis = 200, easing = LinearOutSlowInEasing)
```

- 页面切换用 `AnimatedContent` / `Crossfade`，不要硬切。
- 列表增删用 `animateItem()`。
- 展开收起用 `animateContentSize()`。
- 尊重 `prefers-reduced-motion` 的 Android 等价物：`Settings.Global.ANIMATOR_DURATION_SCALE == 0` 时不做装饰性动画。

## 7. 布局：先选骨架，再排内容

| 宽度 class | dp | 导航 | 面板 | 网格 |
|---|---|---|---|---|
| compact | < 600 | `NavigationBar` | 单栏 | 1 列 |
| medium | 600–839 | `NavigationRail` | 列表 + 详情 | 2 列 |
| expanded | ≥ 840 | `NavigationRail` | 列表 + 详情 + 辅助 | 2–3 列，正文 ≤ 840dp |

- 判断用 `currentWindowAdaptiveInfo()`，不要用 `screenWidthDp` 硬算。
- 正文最大 840dp；表单 640dp；设置页 720dp。平板上不要让一行字横跨整屏。
- `Scaffold(contentWindowInsets = WindowInsets.safeDrawing)`；表单加 `imePadding()`。
- 折叠屏避开铰链；横屏、分屏、自由窗口各看一次。

### 三种 canonical layout

- **Feed**：`LazyVerticalGrid(columns = GridCells.Adaptive(minSize = 280.dp))`；Hero 用 `GridItemSpan(maxLineSpan)` 跨满。
- **List-detail**：`ListDetailPaneScaffold` + `rememberListDetailPaneScaffoldNavigator`；compact 单栏 push，medium/expanded 双栏；返回键用 `navigator.canNavigateBack()`。
- **Supporting pane**：`SupportingPaneScaffold`；主内容 ≥ 60%，辅助面板 `surfaceContainerLow` + `VerticalDivider`，不要用阴影分隔。

> 代码骨架、insets/IME、折叠屏、布局反模式和验收清单见
> `references/layout-recipes.md`。不要凭记忆写 adaptive API。

### 屏幕配方

| 屏幕 | compact | medium / expanded |
|---|---|---|
| 设置 | 单列 `ListItem` 分组 | 左导航 + 右内容，最大 720dp |
| 表单 | 单列 + `imePadding()` | 两列字段或单列最大 640dp |
| 仪表盘 | Hero 卡 + 指标单列 | 2–3 列网格，Hero 跨满 |
| 列表 | 单列 | 双栏 list-detail，或 2 列网格 |
| 空状态 | 图标 + 标题 + 说明 + 一个主操作 | 最大 480dp，居中 |

## 8. 禁止清单

- ❌ `androidx.compose.material.*`（M2，已废弃）
- ❌ `Color(0xFF...)` 出现在 `ui/` 下非 designsystem 文件
- ❌ `Color.White` / `Color.Black` / `Color.Gray`
- ❌ `Modifier.shadow()` 做常规层级
- ❌ 渐变背景（MD3 没有渐变语义，除非品牌明确要求）
- ❌ `CenterAlignedTopAppBar` + 返回箭头做成 iOS 味（标题应左对齐或跟随 M3 规范）
- ❌ 状态栏设不透明纯色（Android 15+ 已废弃）
- ❌ 一屏 3 个以上焦点（三个等大卡片并排 = 0 个焦点）

## 9. 交付自检

1. 所有颜色来自 `colorScheme` / `md3SemanticColors()`？
2. 字号全部来自 `typography`，没有 `.sp` 字面量？
3. 圆角 ≤ 3 种，且来自 `shapes`？
4. 层级靠 `surfaceContainer*` 而不是 `shadow`？
5. 一屏只有一个 filled Button？
6. 深色模式跑过？动态取色（Android 12+）跑过？
7. 空/加载/错误三态都有？
8. 触控区 ≥ 48.dp？
9. 对照过 `references/golden-screen.kt` 的骨架，没有混入 `Emphasized` / `Morph` / `MotionScheme`？
10. compact / medium / expanded、横屏、分屏、折叠态都看过？正文没有横跨整屏？
11. 表单弹键盘不遮输入框？底部内容不被导航栏/手势条遮？
12. `lint-ui.sh --style md3` ERROR = 0？
