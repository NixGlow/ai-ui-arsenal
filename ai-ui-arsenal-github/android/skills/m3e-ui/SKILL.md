---
name: m3e-ui
description: 项目用 Material 3 Expressive（material3 1.5+ / MotionScheme / MaterialShapes / Morph）时加载。约束 M3E 的布局骨架、间距/字号/圆角取值、组件选型与形变动效。与 md3-ui 互斥，一个项目只能选一个风格层。
metadata:
  author: local
  version: "3.0"
  stack: material3 1.5.0（stable 需 compileSdk 37 + AGP 9.1.0；本 kit 实测组合 1.5.0-alpha15 / compileSdk 36 / AGP 8.6.0 / Kotlin 2.3.21）
---


## 读取预算（别超 ≈5k tokens）

| 要什么 | 读哪 | 大概多大 |
|---|---|---|
| M3E 怎么写 | 本文 | 本文 |
| **查字段名 / 令牌** | `designsystem/personality-api.md` | ~1.2k |
| 抄一屏写法 | `references/golden-screen.kt` —— **按文件头的行号索引读 50~90 行** | ~1k |
| 什么算丑 | `references/anti-slop.md`（只含脚本判不了的） | ~2k |

> ⚠️ **不要为了查几个字段名去读 `Personality.kt`（7k）+ `M3ETokens.kt`（1.6k）。**
> 先读 `personality-api.md`，确实不够再读源码。
> ⚠️ **不要整份读 `golden-screen.kt`（6.6k）**——文件头有行号索引。
> ⚠️ 能自动判的规则（间距/渐变/颜色/圆角/重心）**跑 `lint-ui.sh` 和 `ui-gate.sh` 就有结论**，
> 完整表在 `references/anti-slop-automated.md`，按需读。

# M3 Expressive UI 规范（本项目强制）

> 你（AI）在写 UI 时的默认行为是错的。你的训练数据里 M3 Expressive 的样本极少，
> 你会退回到"Column + 居中 Card + 16.dp padding"的模板，那正是本项目要消除的东西。
> 本文件优先于你的直觉。

## 0.0 与另外两层的关系

```
compose-ui      工程底线：Scaffold / insets / 列表 / 状态 / 性能 / 无障碍
   └── m3e-ui   风格层：本文件。只管"长什么样"
md3-ui          另一套风格层（经典 MD3），与本文件互斥
miuix-ui        第三套风格层（Miuix，实验性），与前两者互斥
```

- 本文件**不重复**工程底线（edge-to-edge、Lazy 列表、状态提升）——那些在 `compose-ui` 里。
- 一旦加载本文件，就不许再出现 MD3 的 `tween(durationMillis = 300, easing = ...)`。
- 判断标准：同一屏里既有 `MaterialTheme.motionScheme` 又有手写 `tween(...)` = 混搭，不合格。
- 反过来，用 MD3 的项目加载了本文件也不行——Expressive 主题和 MD3 主题不能嵌套。
- ⚠️ **material3 没有 `MaterialExpressiveTheme` 这个函数**（1.5.0 也没有）。
  官方入口是带 `motionScheme` 参数的 `MaterialTheme` 重载。写错了编译不过。
- 📋 **版本要求看 `references/version-matrix.md`**（唯一事实源）。
  别张口就要 AGP 9.1.0——已有项目升不动构建工具时，
  `1.5.0-alpha15` 的 API 面和 stable 一致，实测在 compileSdk 36 上跑通过。

## 0. 先做五件事，再写第一行代码

0. **读项目根的 `DESIGN.md` 和 `reference/` 参考图**（如果项目里有）。
   那是这个 App 的视觉方向——色板、字体、密度、焦点载体、签名元素。
   **没有它就加载 `android-design-direction` 先定方向。**
   本文件管「怎么排」，`DESIGN.md` 管「长什么样」，两个都管才算完整。
1. **读 `references/composition-recipe.md`，把 6 行填写区答完**（焦点/轴/分层/密度/节奏/细节）。
   答不出来就说明需求没想清楚，先问，不要写。
2. **确认尺寸 Token**：查 `designsystem/personality-api.md` 的 Spacing / IconSize 表
   （工程里通常在 `ui/designsystem/`）。所有尺寸只能从这里取，不许出现字面量 `16.dp`。
   需要看实现时再按行读 `M3ETokens.kt`，不要整份读。
3. **读 `references/golden-screen.kt`**，那是本项目的标准骨架，**能套就套**。
4. **读 `references/anti-slop.md`**，那是历史踩坑清单。

优先级：项目内已有实现 > `golden-screen.kt` > 你的想象 > 官方文档示例
（官方示例只保证 API 正确，不保证好看）。

如果以上任一项拿不到，先说明缺什么，不要开始猜。

## 1. 布局骨架：一个屏幕只有一个主容器

禁止的结构（出现即判定不合格）：

```kotlin
// ❌ 反模式：所有东西塞进一个 Column，靠 Spacer 撑开
Column(Modifier.fillMaxSize().padding(16.dp)) {
    Text("标题", fontSize = 24.sp, fontWeight = FontWeight.Bold)
    Spacer(Modifier.height(16.dp))
    Card { ... }
    Spacer(Modifier.height(16.dp))
    Card { ... }
}
```

强制结构：

```kotlin
Scaffold(
    topBar = { /* TopAppBar / MediumTopAppBar / AppBarWithSearch */ },
    bottomBar = { /* NavigationBar 或 FloatingToolbar，二者不共存 */ },
    floatingActionButton = { /* 只在有唯一主操作时出现，且必须与 bottomBar 错开 */ },
    contentWindowInsets = WindowInsets.safeDrawing,
) { inner ->
    LazyColumn(
        contentPadding = PaddingValues(
            start = M3E.Spacing.screenH,
            end = M3E.Spacing.screenH,
            top = inner.calculateTopPadding() + M3E.Spacing.sectionGap,
            bottom = inner.calculateBottomPadding() + M3E.Spacing.sectionGap,
        ),
        verticalArrangement = Arrangement.spacedBy(M3E.Spacing.itemGap),
    ) { ... }
}
```

规则：

- **列表一律 `LazyColumn` / `LazyVerticalGrid`，禁止 `Column` + `forEach`。**
- **禁止用 `Spacer` 做主要分隔**，用 `Arrangement.spacedBy` 或 `contentPadding`。
- 每个屏幕最多 **1 个** 视觉焦点（大标题、Hero 卡、图表之一）。第二个焦点出现就是错。
- 元素必须**左对齐成一条轴**（`screenH` 一条线），不要有的居中有的左对齐。
- 页面两侧留白 `screenH = 16.dp`，**不许出现 20/18/15 这种随手值**。
- **四个位置是确定的，不是创作的**：栏贴边、FAB 右下角（底栏之上 16dp）、
  Dialog 首屏居中、设置行 label 左控件右。相邻同族部件（≤24dp）连成一个
  视觉 run，同族刻意分开的间距要明显大于合并阈值。行距两档：同族行 8dp、
  区块 16–24dp。完整规则与数值见 ui-patterns 的 tidy-layout 参考。

## 2. 尺寸只允许用这组值

| 用途 | 取值 | Token |
|---|---|---|
| 屏幕左右留白 | 16.dp | `Spacing.screenH` |
| 同组元素间距 | 8.dp | `Spacing.itemGap` |
| 区块之间 | 24.dp | `Spacing.sectionGap` |
| 卡片内 padding | 16.dp（紧凑 12.dp） | `Spacing.cardPad` |
| 大区块留白 | 32.dp / 48.dp | `Spacing.block` / `Spacing.hero` |
| 图标 | 20/24.dp | `IconSize.small` / `.default` |
| 圆角 | 用 `MaterialTheme.shapes.*` | 不写字面量 |
| 触控区最小 | 48.dp | 硬性 |

**字号只能来自 `MaterialTheme.typography`**。禁止 `fontSize = 18.sp` 这种中间值。
需要强调层级时用 **Emphasized 字阶 + 颜色** 区分，不是靠自定义字号。

> `Typography` 在 material3 1.5.0 里是 **30 个 slot**（15 个常规 + 15 个 `Emphasized`）。
> 强调层级优先用 `<slot>Emphasized`——同一字号、更重的字重，密度不变而层级变了。
> 详见 `references/expressive-type.md`。

> `M3E.Shapes.pill` 这类只是 `MaterialTheme.shapes.*` 的快捷别名，取值口径以 Theme 为准；
> 两者取值不一致时，改 Theme，不要改调用点。

## 3. 组件选型决策树（按场景查，不要凭喜好）

| 场景 | 用这个 | 不要用 |
|---|---|---|
| 页面顶部导航 | `TopAppBar` / `MediumTopAppBar`（滚动收缩） | 自绘 Row |
| 底部 3–5 个主导航 | `NavigationBar` | `BottomAppBar` |
| 屏幕悬浮的常用操作 | `HorizontalFloatingToolbar` | FAB 堆一排 |
| 主操作 + 次级操作 | `SplitButton` | 两个并排 Button |
| 一组互斥选项 | `SingleChoiceSegmentedButtonRow` / `ButtonGroup` | 一排 FilterChip |
| 开/关状态 | `Switch`；需要即时形变反馈用 `ToggleButton` | Checkbox |
| 标签筛选 | `FilterChip`（可多选）| Button 加边框 |
| 加载中 | `ContainedLoadingIndicator` / `WavyLinearProgressIndicator` | `CircularProgressIndicator` 转圈 |
| 空状态 | 图标 + `titleMedium` + `bodyMedium` + 一个主按钮，垂直居中于内容区 | 只有一行灰字 |
| 列表项 | `ListItem`（M3E 分段容器版） | 自己 Row + Divider |
| 设置项 | `ListItem` + `Switch` 尾随 | 自定义 Row |

写之前先回答：**这个场景官方有没有现成组件？** 有就必须用。自己拼 = 不合格。

## 4. 动效：只用 MotionScheme，禁止手写曲线

```kotlin
// ❌ 禁止
tween(durationMillis = 300, easing = FastOutSlowInEasing)
// ✅ 二选一
MaterialTheme.motionScheme.defaultSpatialSpec<Float>()   // 位移/缩放/旋转
MaterialTheme.motionScheme.fastSpatialSpec<Float>()      // 小元件
MaterialTheme.motionScheme.defaultEffectsSpec<Float>()   // 透明度/颜色

// ✅ 或者用人格层的类型化 helper（能分 fast/default/bouncy 三档）
val m = LocalPersonality.current.motion
m.bouncySpatial<Float>()    // 按压回弹
m.defaultSpatial<Float>()   // 面板/卡片/转场
m.defaultEffects<Float>()   // 淡入淡出
m.short() / .medium() / .long()   // 时长档
```

- 所有 `animate*AsState`、`AnimatedVisibility`、`animateContentSize` 都要显式传 spec
  （`motionScheme` 或 `personality.motion.*()`）。**不传 = lint WARN**。
- 禁止手写 `durationMillis =`、无限装饰动效（`rememberInfiniteTransition`）——lint 会拦。
- 系统开启「移除动画」时用 `ValueAnimator.areAnimatorsEnabled()` 降级，只保留状态切换。
- 出现 **形变** 的场景（按钮状态切换、chip 选中、加载态）必须用 `MaterialShapes` + `Morph`，
  而不是换一个 `RoundedCornerShape` 了事。
- 背景色/前景色变化用 effects spec，位移用 spatial spec，**不许混用**。
- **MotionScheme 只有三档不够用。** 按压反馈要回弹弹簧（dampingRatio 0.5 / stiffness 200），
  形变要 `bouncySpatial`，状态切换要 `defaultSpatial`。
  弹簧参数写在 `Personality.kt` 的 `PersonalityMotion` 里，不要散在业务代码。
  详见 `references/expressive-motion.md`。

## 4.5 Expressive 三件套（不写这三条 = 没做 Expressive）

API 名字会用不算 Expressive。这三件是**语法**，缺一条就退回"合规的标准 M3"。

### ① 形状：分层 + 具名

- 容器圆角**按容器类型分层**（卡片 24 / 对话框 28 / 输入框 16 / 按钮药丸），
  不许全 App 一个值。**分层才对，全统一才是平庸。**
- 一屏里至少有一个 `MaterialShapes.*` 具名形状承载焦点。
  具名形状全谱见 `references/expressive-shapes.md`。

### ② 形变：形变 + 缩放 + 旋转 + 触感

```kotlin
// 四件套，少一件都只是"能用"
Modifier
    .graphicsLayer { scaleX = 1f - 0.2f * press; scaleY = 1f - 0.2f * press }
    .clip(MorphShape(morph, press))
    .clickable(interactionSource = interaction, indication = null, onClick = {
        haptics.performHapticFeedback(HapticFeedbackType.Confirm); onClick()
    })
```

- `Morph` 来自 `androidx.graphics:graphics-shapes`，**必须加这个依赖**。
- `indication = null` —— 形变本身就是反馈，不要再叠涟漪。
- 形变只给"状态突变"用（按压 / 选中 / 加载），列表项和卡片不要形变。

### ③ 字：Emphasized 字阶

- 一屏至少用到一个 `<slot>Emphasized`。
- Expressive 的字阶比 MD3 **紧凑**（display 32.sp 而不是 57.sp），
  靠**重量**（ExtraBold / Black）分层，不靠尺寸。

## 5. 层次：靠色调，不靠阴影

```kotlin
// ✅
Surface(tonalElevation = 1.dp, shape = MaterialTheme.shapes.large) { ... }
// ❌
Modifier.shadow(8.dp, RoundedCornerShape(12.dp))
```

`Modifier.shadow` 只允许做"浮在内容之上的临时层"（FAB、Toolbar、BottomSheet 展开态）。

## 6. 禁止清单（每条都是历史 bug）

- ❌ Material 2 的 `androidx.compose.material.*`（已废弃）
- ❌ `expressiveDarkColorScheme()` —— **不存在这个函数**，Expressive 调色板只有 light。
  暗色走 `darkColorScheme()` 或 `dynamicDarkColorScheme()`。
- ❌ iOS 风格顶部（居中标题 + 左箭头 chevron）、底部 TabBar 加毛玻璃
- ❌ 硬编码颜色 `Color(0xFF...)`（除 DesignTokens 内）
- ❌ 状态栏设成不透明纯色（Android 16 已禁止）
- ❌ 一个屏幕里 3 种以上圆角半径（但"3 种以内"≠"只有 1 种"，分层是对的）
- ❌ 形变和涟漪同时开（`indication = null` 必须写）
- ❌ 用了 `Morph` 却没加 `androidx.graphics:graphics-shapes` 依赖
- ❌ 全屏一个圆角值（没有形状分层 = 没有性格）
- ❌ 卡片套卡片套卡片
- ❌ 图标混用 Material Symbols 与其他图标库，或只用 Outline 一种字重

## 7. 正向模板：不要发明，先复制

`references/golden-screen.kt` 是验证过的骨架，覆盖了 Hero / 切换器 / 分组列表 / 空状态
四种最常见结构。**新页面的第一版必须是它的变形，不是从零开始写。**

复用时只改三处：数据模型、文案、业务组件。以下结构**原样保留**：

- `Scaffold` + `inner.calculateTopPadding()` 作为 `contentPadding.top` 的基数
- `LazyColumn(verticalArrangement = Arrangement.spacedBy(sectionGap))`
- 一整组列表用 **`SegmentedListItem`**（不是 `ListItem` + 手写 Divider）：
  `shapes = ListItemDefaults.segmentedShapes(index, count)`，
  `colors = ListItemDefaults.segmentedColors(containerColor = surfaceContainer)`。
  **不要**再套一层 Surface——套了之后细缝和首尾圆角跟容器同色，几何全被吃掉
- ⚠️ `ListItem` **没有** `shapes` 参数（只有 clickable / selected / checked 三个重载有），
  分段列表必须用 `SegmentedListItem`，参数顺序：
  `(onClick, shapes, modifier, enabled, leadingContent, trailingContent, overlineContent, supportingContent, …, content)`
  —— 主内容槽叫 **`content`**，不叫 `headlineContent`
- 分隔线 `padding(start = cardPad + icon + cardPad)`，从文字左缘起画
- 空状态四件套：图标 / 主文案 / 副文案 / 出口按钮

**唯一允许偏离的情况**：`golden-screen.kt` 里没有的结构（如分栏、地图、播放器）。
此时先在回复里说明"我是基于黄金样板改的，第 X 区块是新结构"，再写。

## 8. 硬性检查：跑脚本

```bash
./scripts/lint-ui.sh app/src/main/java
```

有 ERROR 必须修完才能交付；WARN 逐条判断，确属合理例外则在该行尾加
`// lint-ignore: <理由>`，**必须写理由**，不能光写标记。

## 8.5 诊断：「这段 UI 一直优化不动」

> 用户说"改了好几版了，还是说不上丑说不上乱，但就是很难受"——
> 这不是执行力问题，是**缺梯度**。先分诊，再动手改。

按顺序问自己三个问题，**先回答再改代码**：

### 问题一：这一屏的焦点比是多少？

```bash
./scripts/ui-render.sh && ./scripts/ui-gate.sh build/ui-shots
```

看 `焦点比`（自 v3.9.12 起**只提示、不阻塞**）。

- **≈ 1** → 先读 `build/ui-thumbs/*.thumb.png`：是不是「大卡片 + 主按钮」
  被算成了两块？三问确认第一眼没有落点，再拉 Hero。
- **明显偏弱 / 一块独大** → 按屏型看提示（`--profile list|detail|…`），
  层级以缩略图三问为准，别照着数字堆色块。

### 问题二：重心在哪？

看 `内容重心`（屏幕中点 = 50%）与 `内容高度`（占屏高百分之几）。

> ⚠️ **只看「底部留白」会误伤短列表。** 底部留白大有两种成因：
> 内容本来就填不满屏（正常），或内容被硬挪到中段（病灶）。
> 门禁用的是复合条件：既空（>50%）又内容稀少（<35% 屏高）才判失败。

- **< 38%** → **重心浮在上面**。内容全挤在上半屏，下半屏空着。
  典型病因：用 `fillParentMaxHeight(0.72f)` 把内容硬往下挪，结果反而更空。
  修法：空状态用 `Box(contentAlignment = Center)` 居中，给 `heightIn(min = …)`。
- **> 62%** → 内容沉在底部，往上收。
- **正常** → 往下一问。

### 问题三：节奏和轴线对吗？

- `孤立间隙档数` ≥ 2 → 有只用一次的间距。收敛到 itemGap / sectionGap。
- `间隙离群比` > 3 → 中间空了个大洞。找出那个孤立的间距。
- `左缘轴线档数` ≥ 3 → 内容在漂。所有左缘落到 screenH 的整数倍。

### 三条都正常，但用户还是说难看

那就不是布局问题，是**没有靶子**——这一屏没有设计方向，
只是「合规的标准 M3」。这时候要做的不是继续调 spacing，是：

1. 加载 `android-design-direction`，检查项目有没有 `DESIGN.md`
2. 没有 → 生成一份，让用户确认
3. 有 → 逐条核对这一屏有没有体现第 5 节（焦点载体）和第 6 节（签名元素）

**先分诊再改。** 直接调字号/间距去"让它好看点"，
是在没有反馈的情况下盲改——改十次还是平庸。

## 9. 交付前自检（逐条回答，不要跳过）

0. `lint-ui.sh` 是否 ERROR = 0？
1. 所有 dp/sp 是否都来自 Token 或 Theme？
2. 屏幕是否只有一个视觉焦点？
3. 元素是否共用一条左侧基线？
4. 是否存在 `Spacer` 被当作主要分隔使用？
5. 所有动效 spec 是否都来自 `motionScheme`？
6. 是否每个交互元件都有 ≥48.dp 触控区？
7. 深色模式下是否验证过（`isSystemInDarkTheme()`）？
8. 是否用到了至少一个 Expressive 组件（FloatingToolbar / ButtonGroup / SplitButton /
   WavyProgress / ContainedLoadingIndicator / MaterialShapes）？
8.5 **Expressive 三件套是否齐全**：具名形状？真形变（四件套）？Emphasized 字阶？
8.6 弹簧参数是否来自 `Personality`，而不是业务代码里手写数字？
9. **是否渲染并看过图？** `./scripts/ui-render.sh` → **Read 那张 PNG** →
   `./scripts/ui-gate.sh` 退出码是否为 0？

第 9 条是 v2 引入的（v3 保留），也是最重要的一条：
**前 8 条全过但没看图 = 合规且平庸。**
lint 查写法，门禁查渲染，两者不能互相替代。

任一条不通过，先修再交付，不要交付后再说"可以进一步优化"。
